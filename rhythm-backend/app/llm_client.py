import json
import os
import re
from dataclasses import dataclass
from datetime import datetime
from typing import Any

import httpx
from pydantic import ValidationError

from app.item_intent import POLICY_PATTERN, split_label, split_policy
from app.models import CreateTask, ParseRequest, ParseResponse, UpdateTask
from app.prompts import build_system_prompt, build_user_prompt
from app.time_intent import parse_timing


LUNA_MODEL = "gpt-6-luna"


class LLMProviderError(RuntimeError):
    """Raised when the configured LLM provider cannot return a usable response."""


@dataclass(frozen=True)
class LLMSettings:
    api_key: str
    base_url: str
    model: str
    timeout_seconds: float
    max_tokens: int
    temperature: float

    @classmethod
    def from_env(cls) -> "LLMSettings":
        return cls(
            api_key=os.getenv("OPENAI_API_KEY", ""),
            base_url=os.getenv("OPENAI_BASE_URL", "https://api.openai.com/v1"),
            model=os.getenv("LLM_MODEL", LUNA_MODEL),
            timeout_seconds=float(os.getenv("LLM_TIMEOUT_SECONDS", "30")),
            max_tokens=int(os.getenv("LLM_MAX_TOKENS", "1000")),
            temperature=float(os.getenv("LLM_TEMPERATURE", "0.2")),
        )


class LLMClient:
    def __init__(self, settings: LLMSettings | None = None) -> None:
        self.settings = settings or LLMSettings.from_env()

    @property
    def is_configured(self) -> bool:
        return bool(self.settings.api_key)

    async def parse_utterance(self, request: ParseRequest) -> ParseResponse:
        now = request.now()

        if not self.is_configured:
            return fallback_parse(request, now)

        payload = self._build_chat_payload(request, now, include_response_format=True)
        try:
            data = await self._post_chat_completion(payload)
        except LLMProviderError as error:
            if "response_format" not in str(error):
                raise
            payload = self._build_chat_payload(request, now, include_response_format=False)
            data = await self._post_chat_completion(payload)

        content = _extract_message_content(data)
        parsed = _parse_json_object(content)
        parsed.setdefault("create_tasks", [])
        parsed.setdefault("update_tasks", [])
        parsed.setdefault("confidence", 0.7)
        parsed["source"] = "llm"
        try:
            return ParseResponse.model_validate(parsed)
        except (ValidationError, OverflowError) as error:
            raise LLMProviderError("LLM returned invalid task data") from error

    def _build_chat_payload(
        self,
        request: ParseRequest,
        now: datetime,
        include_response_format: bool,
    ) -> dict[str, Any]:
        payload: dict[str, Any] = {
            "model": self.settings.model,
            "messages": [
                {"role": "system", "content": build_system_prompt(request, now)},
                {"role": "user", "content": build_user_prompt(request)},
            ],
        }

        if self.settings.model == LUNA_MODEL:
            payload["max_completion_tokens"] = self.settings.max_tokens
            payload["reasoning_effort"] = "none"
        else:
            # Keep the existing request shape for older OpenAI-compatible providers.
            payload["max_tokens"] = self.settings.max_tokens
            payload["temperature"] = self.settings.temperature

        if include_response_format:
            payload["response_format"] = {"type": "json_object"}

        return payload

    async def _post_chat_completion(self, payload: dict[str, Any]) -> dict[str, Any]:
        url = f"{self.settings.base_url.rstrip('/')}/chat/completions"
        headers = {
            "Authorization": f"Bearer {self.settings.api_key}",
            "Content-Type": "application/json",
        }

        try:
            async with httpx.AsyncClient(timeout=self.settings.timeout_seconds) as client:
                response = await client.post(url, headers=headers, json=payload)
        except httpx.HTTPError as error:
            raise LLMProviderError("LLM provider request failed") from error

        if response.status_code >= 400:
            if response.status_code in (400, 422) and "response_format" in response.text:
                raise LLMProviderError("Unsupported response_format")
            raise LLMProviderError(f"LLM provider returned {response.status_code}")

        try:
            return response.json()
        except json.JSONDecodeError as error:
            raise LLMProviderError("LLM provider returned non-JSON response") from error


def fallback_parse(request: ParseRequest, now: datetime | None = None) -> ParseResponse:
    now = now or request.now()
    create_tasks: list[CreateTask] = []
    update_tasks: list[UpdateTask] = []
    previous = None

    for segment in _split_segments(request.utterance, now):
        policy, content = split_policy(segment)
        update = _fallback_update(content, now, previous)
        if update:
            update_tasks.append(update)
            previous = update.new_schedule_start
            continue

        parsed = parse_timing(content, now, previous)
        explicit_type, name = split_label(parsed.title)
        hints = {"item_type": explicit_type, "move_policy": policy}
        title = _fallback_title(name) or segment
        if parsed.timing.deadline:
            title = re.sub(r"^(?:完成|做完|(?:complete|finish)\b)\s*", "", title, flags=re.I) or title
        create_tasks.append(
            CreateTask(
                title=title,
                schedule_description=parsed.description,
                schedule_start=parsed.start,
                priority=_fallback_priority(segment),
                **{key: value for key, value in hints.items() if value},
                **parsed.timing.model_dump(),
            )
        )
        previous = create_tasks[-1].schedule_start

    if not create_tasks and not update_tasks:
        create_tasks.append(
            CreateTask(
                title=_fallback_title(request.utterance) or request.utterance.strip(),
                priority=_fallback_priority(request.utterance),
            )
        )

    return ParseResponse(
        create_tasks=create_tasks,
        update_tasks=update_tasks,
        confidence=0.45,
        source="backend_fallback",
    )


def _extract_message_content(data: dict[str, Any]) -> str:
    try:
        return data["choices"][0]["message"]["content"]
    except (KeyError, IndexError, TypeError) as error:
        raise LLMProviderError("LLM provider response is missing message content") from error


def _parse_json_object(content: str) -> dict[str, Any]:
    if not isinstance(content, str):
        raise LLMProviderError("LLM response contained no text")
    text = content.strip()

    if text.startswith("```"):
        text = re.sub(r"^```(?:json)?\s*", "", text, flags=re.IGNORECASE)
        text = re.sub(r"\s*```$", "", text)

    start = text.find("{")
    end = text.rfind("}")
    if start == -1 or end == -1 or end <= start:
        raise LLMProviderError("LLM message did not include a JSON object")

    try:
        parsed = json.loads(text[start : end + 1])
    except json.JSONDecodeError as error:
        raise LLMProviderError("LLM message included invalid JSON") from error

    if not isinstance(parsed, dict):
        raise LLMProviderError("LLM JSON response must be an object")

    return parsed


def _split_segments(text: str, now: datetime) -> list[str]:
    pattern = (
        rf"\s+(?:and|then|also)\s+|[,，](?!\s*(?:必须|最晚|务必|截止|不得晚于|尽量|must by|{POLICY_PATTERN}))"
        r"\s*(?:then|and)?\s*|[。;；\n]|然后|还要|顺便|另外|同时|接着|并且"
    )
    segments = []
    start = 0
    for separator in re.finditer(pattern, text, flags=re.IGNORECASE):
        part = text[start:separator.start()].strip()
        # A pause after a time alone (“明天下午三点，写周报”) belongs
        # to the following item. A complete appointment starts a new clause.
        if part and separator[0].startswith((",", "，")):
            timing = parse_timing(part, now)
            if timing.description and not timing.title.strip():
                continue
        if part:
            segments.append(part)
        start = separator.end()
    if tail := text[start:].strip():
        segments.append(tail)
    return segments


def _fallback_update(segment: str, now: datetime, previous: datetime | None) -> UpdateTask | None:
    # The original target's time is a filter. The new time never is.
    move = re.search(
        r"往后推|向后推|往后挪|推迟到?|延后|延迟|改到|移到|改成|稍后|等会|"
        r"\b(?:reschedule|move|snooze|later)\b", segment, re.I,
    )
    if move:
        original = segment[:move.start()]
        destination = segment[move.end():]
        if not original.strip() and re.search(r"\bto\b", destination, re.I):
            original, destination = re.split(r"\bto\b", destination, maxsplit=1, flags=re.I)
        parsed = parse_timing(destination, now, previous)
        explicit_type, target = split_label(_fallback_title(original or parsed.title))
        snooze = parsed.timing.time_kind == "unscheduled" and not parsed.timing.deadline
        delay = None
        if snooze:
            delay = parsed.timing.duration_minutes or 30
            parsed.timing.duration_minutes = None
        return UpdateTask(
            action="task_snoozed" if snooze else "task_rescheduled",
            item_type=explicit_type,
            target_description=target or segment,
            title_keywords=_fallback_keywords(target),
            time_reference=_fallback_time_reference(original),
            is_multiple=_is_multiple_reference(segment),
            snooze_duration=delay,
            new_schedule_description=parsed.description,
            new_schedule_start=parsed.start,
            **parsed.timing.model_dump(),
        )

    command = _fallback_title(segment)
    mappings = [
        (r"done|finished|completed?|完成|做完", "task_completed"),
        (r"pause|stop|暂停", "task_paused"),
        (r"resume|continue|继续", "task_resumed"),
        (r"skip|not today|跳过|今天不做", "task_skipped"),
        (r"delete|remove|cancel|删除|取消", "task_deleted"),
        (r"start|begin|开始", "task_started"),
    ]
    for pattern, action in mappings:
        match = re.match(rf"(?:{pattern})(?![A-Za-z])", command, re.I)
        if match:
            # A goal to finish by a deadline must not mark an existing task done.
            if action == "task_completed" and parse_timing(segment, now).timing.deadline:
                return None
            explicit_type, target = split_label(command[match.end():].strip())
            return UpdateTask(
                action=action,
                item_type=explicit_type,
                target_description=target or segment,
                title_keywords=_fallback_keywords(target),
                time_reference=_fallback_time_reference(segment),
                is_multiple=_is_multiple_reference(segment),
            )
    return None


def _fallback_title(text: str) -> str:
    text = re.sub(
        r"^(?:(?:remind me to|add a task to|add task to|add\b|please\b|帮我|安排|"
        r"提醒我|添加一个|添加|新增|我要|把|请|将)\s*)+",
        "", text.strip(), flags=re.I,
    )
    text = re.sub(r"[,，]\s*(?:完成|提交|结束)$", "", text.strip())
    return re.sub(r"\s+", " ", text).strip(" ，,。.!?")


def _fallback_priority(text: str) -> str:
    lowered = text.lower()
    if any(token in lowered for token in ["urgent", "important", "asap", "紧急", "重要"]):
        return "urgent"
    if any(token in lowered for token in ["whenever", "low priority", "maybe", "有空", "不急"]):
        return "low"
    return "normal"


def _fallback_keywords(text: str) -> list[str]:
    stop_words = {
        "the",
        "a",
        "an",
        "to",
        "for",
        "my",
        "this",
        "that",
        "with",
        "and",
        "or",
        "is",
        "it",
        "start",
        "done",
        "complete",
        "delete",
        "remove",
    }
    tokens = re.findall(r"[A-Za-z0-9]+|[\u4e00-\u9fff]+", text.lower())
    keywords = [token for token in tokens if len(token) > 1 and token not in stop_words]
    return keywords[:5]


def _fallback_time_reference(text: str) -> str | None:
    lowered = text.lower()
    if any(token in lowered for token in ["morning", "早上", "上午"]):
        return "morning"
    if any(token in lowered for token in ["afternoon", "下午"]):
        return "afternoon"
    if any(token in lowered for token in ["evening", "tonight", "晚上", "今晚"]):
        return "evening"
    return None


def _is_multiple_reference(text: str) -> bool:
    lowered = text.lower()
    return bool(re.search(r"\b(?:all|everything)\b|全部|所有|都", lowered))
