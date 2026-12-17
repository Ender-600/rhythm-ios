"""HTTP contract tests. Every provider call is stubbed, including failures."""

import asyncio
import json
import unittest
from unittest.mock import AsyncMock, patch

import httpx

from app.llm_client import LLMClient, LLMProviderError, LLMSettings
from app.main import create_app


class ParseTests(unittest.TestCase):
    def setUp(self):
        settings = LLMSettings("", "https://example.invalid", "stub", 1, 1000, 0)
        with patch.object(LLMSettings, "from_env", return_value=settings):
            self.app = create_app()

    def request(self, method, path, **kwargs):
        async def call():
            transport = httpx.ASGITransport(app=self.app)
            async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
                return await client.request(method, path, **kwargs)
        return asyncio.run(call())

    def parse(self, text, **changes):
        request = {
            "utterance": text,
            "timezone": "Asia/Shanghai",
            "local_time": "2026-12-31T07:00:00Z",
        }
        response = self.request("POST", "/api/v1/parse", json={**request, **changes})
        self.assertEqual(response.status_code, 200, response.text)
        return response.json()

    def test_window_is_not_duration(self):
        for text in ("今晚看书半小时", "read for 30 minutes tonight"):
            with self.subTest(text=text):
                result = self.parse(text)
                self.assertEqual(result["source"], "backend_fallback")
                task, = result["create_tasks"]
                self.assertEqual(task["time_kind"], "window")
                self.assertTrue(task["is_flexible"])
                self.assertEqual(task["duration_minutes"], 30)
                self.assertEqual(task["allowed_windows"], [{
                    "start": "2026-12-31T19:00:00+08:00",
                    "end": "2026-12-31T22:00:00+08:00",
                }])
                self.assertEqual(task["schedule_start"], "2026-12-31T19:00:00+08:00")
                self.assertEqual(task["schedule_end"], "2026-12-31T19:30:00+08:00")

    def test_type_and_move_policy_are_independent(self):
        for text, kind, policy in (
            ("明天下午三点面试", "event", "fixed"),
            ("明天下午三点写周报", "task", "fixed"),
            ("明天找时间写周报", "task", "proposeOnly"),
            ("明天下午三点开会，时间可以调整", "event", "proposeOnly"),
            ("明天下午三点写周报，可以改期", "task", "proposeOnly"),
            ("明天下午三点写周报，不可以调整", "task", "fixed"),
            ("写周报，不可以调整", "task", "fixed"),
            ("team meeting at 3 PM, flexible", "event", "proposeOnly"),
            ("team meeting at 3 PM, do not move", "event", "fixed"),
            ("write the report, not flexible", "task", "fixed"),
            ("write the report at 3 PM", "task", "fixed"),
        ):
            with self.subTest(text=text):
                row, = self.parse(text)["create_tasks"]
                self.assertEqual((row["item_type"], row["move_policy"]), (kind, policy))
                self.assertFalse(row["needs_confirmation"])
                self.assertEqual(row["is_interview"], "面试" in text)
        row, = self.parse("明天下午三点开会，时间可以调整")["create_tasks"]
        self.assertEqual(row["title"], "开会")
        self.assertEqual(row["time_kind"], "exact")
        self.assertFalse(row["is_flexible"])

    def test_pauses_and_movement_qualifiers_stay_with_the_item(self):
        row, = self.parse("明天下午三点，写周报")["create_tasks"]
        self.assertEqual((row["title"], row["schedule_start"]), ("写周报", "2027-01-01T15:00:00+08:00"))
        event, task = self.parse("明天下午三点面试，不能改期，五点写周报，可以调整")["create_tasks"]
        self.assertEqual((event["title"], event["move_policy"]), ("面试", "fixed"))
        self.assertEqual((task["title"], task["move_policy"]), ("写周报", "proposeOnly"))
        for prefix, qualifier in (("写周报", "不允许改期"), ("写周报", "不能自动调整"),
                                  ("write report", "cannot be rescheduled"), ("write report", "not negotiable")):
            with self.subTest(qualifier=qualifier):
                result = self.parse(f"{prefix}, {qualifier}")
                row, = result["create_tasks"]
                self.assertEqual((row["title"], row["move_policy"]), (prefix, "fixed"))
                self.assertEqual(result["update_tasks"], [])

    def test_interview_preparation_and_follow_up_are_work(self):
        for text in (
            "明天准备面试，然后明天下午三点参加面试，写面试笔记",
            "prepare for interview then interview at 3pm then write interview notes",
        ):
            with self.subTest(text=text):
                rows = self.parse(text)["create_tasks"]
                self.assertEqual([r["item_type"] for r in rows], ["task", "event", "task"])
                self.assertEqual([r["is_interview"] for r in rows], [False, True, False])
                self.assertFalse(any(r["needs_confirmation"] for r in rows))
        rows = self.parse("查航班，然后明早九点的航班，写会议纪要")["create_tasks"]
        self.assertEqual([r["item_type"] for r in rows], ["task", "event", "task"])
        rows = self.parse("book a flight then flight at 5pm")["create_tasks"]
        self.assertEqual([r["item_type"] for r in rows], ["task", "event"])

    def test_event_time_requires_confirmation_without_an_exact_start(self):
        for text in ("周五晚上和朋友吃饭", "dinner with friends on Friday evening"):
            row, = self.parse(text)["create_tasks"]
            self.assertEqual((row["item_type"], row["move_policy"]), ("event", "fixed"))
            self.assertTrue(row["needs_confirmation"])
            self.assertEqual(row["time_kind"], "window")
            self.assertEqual(row["allowed_windows"][0]["start"], "2027-01-01T19:00:00+08:00")
        row, = self.parse("聚餐")["create_tasks"]
        self.assertEqual(row["item_type"], "event")
        self.assertTrue(row["needs_confirmation"])
        self.assertIsNone(row["schedule_start"])
        row, = self.parse("周五之前交作业")["create_tasks"]
        self.assertEqual(row["item_type"], "task")
        self.assertIsNone(row["schedule_start"])
        self.assertEqual(row["deadline"], "2027-01-01T00:00:00+08:00")

    def test_unclear_type_and_explicit_spoken_labels(self):
        row, = self.parse("明天下午三点小王")["create_tasks"]
        self.assertTrue(row["needs_confirmation"])
        self.assertEqual(row["move_policy"], "fixed")
        for text, kind in (("新建事件：明天下午三点小王", "event"),
                           ("task: team meeting at 3pm", "task"), ("明天下午三点任务：面试", "task")):
            row, = self.parse(text)["create_tasks"]
            self.assertEqual(row["item_type"], kind)
            self.assertFalse(row["needs_confirmation"])
            self.assertFalse(row["is_interview"])

    def test_update_type_filters_never_change_permissions(self):
        for text, kind in (("把面试改到明天下午三点", "event"), ("取消会议", "event"),
                           ("把准备面试改到明天上午", "task"), ("把活动：小王改到明早", "event"),
                           ("move the interview to next Tuesday at 4pm", "event"), ("往后推半小时", None)):
            row, = self.parse(text)["update_tasks"]
            self.assertEqual(row["item_type"], kind, text)
            self.assertNotIn("move_policy", row)

    def test_date_rollover_exact_and_unscheduled(self):
        a, b = self.parse("明天下午三点半开会一个半小时，然后做饭45分钟")["create_tasks"]
        self.assertEqual((a["title"], a["time_kind"], a["duration_minutes"]), ("开会", "exact", 90))
        self.assertFalse(a["is_flexible"])
        self.assertEqual(a["schedule_start"], "2027-01-01T15:30:00+08:00")
        self.assertEqual(a["schedule_end"], "2027-01-01T17:00:00+08:00")
        self.assertEqual((b["title"], b["time_kind"], b["duration_minutes"]), ("做饭", "unscheduled", 45))
        self.assertIsNone(b["schedule_start"])

    def test_mixed_items_share_only_implicit_clock_context(self):
        for clock, start in (
            ("五点", "2027-01-01T17:00"),
            ("五点到六点", "2027-01-01T17:00"),
            ("上午五点", "2027-01-01T05:00"),
            ("05:00", "2027-01-01T05:00"),
            ("18:00", "2027-01-01T18:00"),
            ("今天五点", "2026-12-31T05:00"),
            ("后天下午五点", "2027-01-02T17:00"),
            ("半小时后", "2026-12-31T15:30"),
        ):
            with self.subTest(clock=clock):
                event, task = self.parse(f"明天下午三点面试，然后{clock}写周报")["create_tasks"]
                self.assertEqual((event["item_type"], task["item_type"]), ("event", "task"))
                self.assertEqual(event["schedule_start"], "2027-01-01T15:00:00+08:00")
                self.assertEqual(task["schedule_start"], start + ":00+08:00")
        update, = self.parse("明天下午三点面试，然后把周报改到五点")["update_tasks"]
        self.assertEqual(update["new_schedule_start"], "2027-01-01T17:00:00+08:00")
        _, task = self.parse("interview tomorrow at 3pm then write the report at 5am")["create_tasks"]
        self.assertEqual(task["schedule_start"], "2027-01-01T05:00:00+08:00")

    def test_exact_appointment_vs_bounded_effort(self):
        a, b = self.parse("今晚七点到九点开会，然后明晚七点到九点之间读书半小时")["create_tasks"]
        self.assertEqual((a["time_kind"], a["duration_minutes"]), ("exact", 120))
        self.assertFalse(a["allowed_windows"])
        self.assertEqual((b["time_kind"], b["duration_minutes"]), ("window", 30))
        self.assertEqual(b["allowed_windows"][0]["end"], "2027-01-01T21:00:00+08:00")
        self.assertEqual(b["schedule_end"], "2027-01-01T19:30:00+08:00")

    def test_time_zones_and_expired_windows(self):
        task, = self.parse("今晚看书", local_time="2026-12-31T15:20:00Z")["create_tasks"]
        self.assertEqual(task["allowed_windows"][0]["start"], "2026-12-31T19:00:00+08:00")
        self.assertIsNone(task["schedule_end"])
        self.assertIsNone(task["duration_minutes"])
        task, = self.parse("明天读书", timezone="America/New_York",
                           local_time="2026-03-07T11:00:00Z")["create_tasks"]
        self.assertEqual(task["allowed_windows"], [{
            "start": "2026-03-08T00:00:00-05:00",
            "end": "2026-03-09T00:00:00-04:00",
        }])
        self.assertEqual(task["schedule_start"], "2026-03-08T09:00:00-04:00")

    def test_reschedule_preserves_duration_and_original_filter(self):
        task, = self.parse("把跑步改到明早")["update_tasks"]
        self.assertEqual(task["action"], "task_rescheduled")
        self.assertEqual(task["time_kind"], "window")
        self.assertEqual(task["title_keywords"], ["跑步"])
        self.assertIsNone(task["time_reference"])
        self.assertIsNone(task["duration_minutes"])
        self.assertIsNone(task["new_schedule_end"])
        self.assertEqual(task["new_schedule_start"], "2027-01-01T09:00:00+08:00")
        task, = self.parse("把上午的周报改到今晚七点半写30分钟")["update_tasks"]
        self.assertEqual(task["time_reference"], "morning")
        self.assertEqual(task["new_schedule_start"], "2026-12-31T19:30:00+08:00")
        self.assertEqual(task["new_schedule_end"], "2026-12-31T20:00:00+08:00")

    def test_reschedule_with_deadline(self):
        task, = self.parse("把跑步改到今晚七点半，必须在21:00前完成")["update_tasks"]
        self.assertEqual(task["new_schedule_start"], "2026-12-31T19:30:00+08:00")
        self.assertEqual(task["deadline"], "2026-12-31T21:00:00+08:00")
        self.assertTrue(task["deadline_is_hard"])

    def test_relative_time_and_delay_do_not_change_effort(self):
        result = self.parse("半小时后提醒我喝水，帮我往后推45分钟")
        reminder, = result["create_tasks"]
        self.assertEqual(reminder["schedule_start"], "2026-12-31T15:30:00+08:00")
        self.assertIsNone(reminder["duration_minutes"])
        delay, = result["update_tasks"]
        self.assertEqual(delay["snooze_duration"], 45)
        self.assertIsNone(delay["duration_minutes"])
        self.assertFalse(delay["title_keywords"])

    def test_deadline_in_a_goal_is_not_a_completion_event(self):
        for utterance in ("必须在明天下午五点前完成周报半小时", "完成周报，必须在明天17:00前"):
            result = self.parse(utterance)
            self.assertEqual(result["update_tasks"], [])
            task, = result["create_tasks"]
            self.assertEqual(task["title"], "周报")
            self.assertTrue(task["deadline_is_hard"])
            self.assertIsNone(task["schedule_start"])
            self.assertEqual(task["deadline"], "2027-01-01T17:00:00+08:00")
        done, = self.parse("完成周报")["update_tasks"]
        self.assertEqual(done["action"], "task_completed")

    def test_hard_deadline_and_soft_target_are_distinct(self):
        a, b = self.parse("必须在明天下午五点前交周报，然后尽量在今天17:00前写报告")["create_tasks"]
        self.assertEqual(a["deadline"], "2027-01-01T17:00:00+08:00")
        self.assertTrue(a["deadline_is_hard"])
        self.assertIsNone(a["schedule_start"])
        self.assertEqual(b["deadline"], "2026-12-31T17:00:00+08:00")
        self.assertFalse(b["deadline_is_hard"])
        self.assertIsNone(b["schedule_start"])
        task, = self.parse("今晚看书半小时，必须在19:20前完成")["create_tasks"]
        self.assertTrue(task["deadline_is_hard"])
        self.assertEqual(task["time_kind"], "window")
        self.assertIsNone(task["schedule_start"])
        self.assertIsNone(task["schedule_end"])
        self.assertEqual(task["duration_minutes"], 30)

    def test_no_unsafe_date_or_accidental_batch(self):
        task, = self.parse("明天02:30开会", timezone="America/New_York",
                           local_time="2026-03-07T11:00:00Z")["create_tasks"]
        self.assertIsNone(task["schedule_start"])
        self.assertEqual(task["time_kind"], "unscheduled")
        target, = self.parse("delete call")["update_tasks"]
        self.assertFalse(target["is_multiple"])

    def test_invalid_request(self):
        for fields in (
            {"timezone": "Unknown/Nowhere"}, {"timezone": "../UTC"},
            {"local_time": "2026-07-01T10:30:00"}, {"utterance": "   "},
            {"existing_tasks": [{"title": "t"}] * 21},
        ):
            with self.subTest(fields=fields):
                response = self.request("POST", "/api/v1/parse", json={"utterance": "hello", **fields})
                self.assertEqual(response.status_code, 422)

    def test_old_request_and_health(self):
        response = self.request("POST", "/api/v1/parse", json={"utterance": "买牛奶"})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["create_tasks"][0]["title"], "买牛奶")
        self.assertFalse(self.request("GET", "/health").json()["llm_configured"])

    def test_luna_default_and_json_retry(self):
        env = {"OPENAI_API_KEY": "stub", "LLM_MAX_TOKENS": "1500", "LLM_TEMPERATURE": "0.2"}
        with patch.dict("os.environ", env, clear=True):
            self.app = create_app()
        self.assertEqual(self.request("GET", "/health").json()["model"], "gpt-6-luna")
        stub = AsyncMock(side_effect=[
            LLMProviderError("Unsupported response_format"),
            {"choices": [{"message": {"content": '{"create_tasks":[{"title":"面试"}]}'}}]},
        ])
        with patch.object(LLMClient, "_post_chat_completion", stub):
            result = self.parse("明天面试")
        self.assertEqual(result["source"], "llm")
        first, retry = (call.args[0] for call in stub.await_args_list)
        self.assertEqual(first["model"], "gpt-6-luna")
        self.assertEqual(first["max_completion_tokens"], 1500)
        self.assertEqual(first["reasoning_effort"], "none")
        self.assertNotIn("max_tokens", first)
        self.assertNotIn("temperature", first)
        self.assertEqual(first["response_format"], {"type": "json_object"})
        self.assertEqual(retry, {key: value for key, value in first.items() if key != "response_format"})

    def test_legacy_model_override_preserves_sampling_options(self):
        env = {"OPENAI_API_KEY": "stub", "LLM_MODEL": "gpt-4o-mini", "LLM_TEMPERATURE": "0.4"}
        with patch.dict("os.environ", env, clear=True):
            self.app = create_app()
        stub = AsyncMock(return_value={"choices": [{"message": {"content": "{}"}}]})
        with patch.object(LLMClient, "_post_chat_completion", stub):
            self.parse("明天面试")
        payload = stub.await_args.args[0]
        self.assertEqual(payload["model"], "gpt-4o-mini")
        self.assertEqual(payload["max_tokens"], 1000)
        self.assertEqual(payload["temperature"], 0.4)
        self.assertNotIn("max_completion_tokens", payload)
        self.assertNotIn("reasoning_effort", payload)

    def llm(self, contents, **context):
        stub = AsyncMock(return_value={"choices": [{"message": {"content": json.dumps(contents)}}]})
        with patch.object(LLMClient, "is_configured", True), patch.object(LLMClient, "_post_chat_completion", stub):
            response = self.request("POST", "/api/v1/parse", json={
                "utterance": "改到明晚", "timezone": "Asia/Shanghai",
                "existing_tasks": [{"title": "target", "id": "private-id", "notes": "private-note", **context}],
                "history": "private-history",
            })
        return response, stub.await_args.args[0]["messages"]

    def test_typed_context_and_provider_drafts(self):
        response, messages = self.llm({
            "create_tasks": [
                {"title": "interview", "time_kind": "exact", "schedule_start": "2027-01-01T10:00:00Z"},
                {"title": "Kim", "item_type": "event", "needs_confirmation": False},
                {"title": "Kim", "item_type": "task", "move_policy": "automatic"},
                {"title": "Kim", "item_type": "task", "is_interview": True},
            ],
            "update_tasks": [{"target_description": "Kim", "action": "task_rescheduled",
                              "item_type": "event", "move_policy": "automatic"}],
        }, item_type="task", move_policy="automatic")
        self.assertEqual(response.status_code, 200, response.text)
        self.assertIn("item_type", messages[0]["content"])
        self.assertIn("move_policy", messages[0]["content"])
        self.assertEqual(json.loads(messages[1]["content"])["existing_tasks"], [
            {"title": "target", "item_type": "task", "move_policy": "automatic"},
        ])
        first, unclear, untrusted, mistaken = response.json()["create_tasks"]
        self.assertEqual((first["item_type"], first["move_policy"]), ("event", "fixed"))
        self.assertTrue(first["is_interview"])
        self.assertTrue(unclear["needs_confirmation"])
        self.assertTrue(untrusted["needs_confirmation"])
        self.assertEqual(untrusted["move_policy"], "proposeOnly")
        self.assertFalse(mistaken["is_interview"])
        self.assertTrue(mistaken["needs_confirmation"])
        update, = response.json()["update_tasks"]
        self.assertEqual(update["item_type"], "event")
        self.assertNotIn("move_policy", update)

    def test_invalid_item_metadata_is_rejected(self):
        for invalid in ({"item_type": "other"}, {"move_policy": "editable"}):
            response = self.request("POST", "/api/v1/parse", json={
                "utterance": "hello", "existing_tasks": [{"title": "test", **invalid}],
            })
            self.assertEqual(response.status_code, 422)
        for invalid in ({"item_type": "other"}, {"move_policy": "editable"},
                        {"needs_confirmation": "false"}, {"is_interview": 1}):
            response, _ = self.llm({"create_tasks": [{"title": "private-title", **invalid}]})
            self.assertEqual(response.status_code, 502)
            self.assertNotIn("private-title", response.text)

    def test_provider_context_is_limited_and_separated(self):
        response, messages = self.llm({"update_tasks": [{
            "action": "task_rescheduled",
            "target_description": "target",
            "time_kind": "window",
            "allowed_windows": [{"start": "2026-08-01T19:00:00+08:00", "end": "2026-08-01T22:00:00+08:00"}],
            "duration_minutes": 25,
        }]})
        self.assertEqual(response.status_code, 200, response.text)
        changed, = response.json()["update_tasks"]
        self.assertEqual(changed["new_schedule_end"], "2026-08-01T19:25:00+08:00")
        self.assertNotIn("private-", str(messages))
        self.assertNotIn("改到明晚", messages[0]["content"])
        self.assertEqual(json.loads(messages[1]["content"])["existing_tasks"], [{"title": "target"}])

    def test_legacy_provider_output_stays_unclassified(self):
        response, _ = self.llm({"create_tasks": [{
            "title": "read", "schedule_start": "2026-08-01T19:00:00+08:00",
            "schedule_end": "2026-08-01T22:00:00+08:00", "is_flexible": True,
        }]})
        self.assertEqual(response.status_code, 200)
        task, = response.json()["create_tasks"]
        self.assertIsNone(task["duration_minutes"])
        self.assertIsNone(task["time_kind"])
        self.assertFalse(task["deadline_is_hard"])

    def test_invalid_provider_output_is_redacted(self):
        for invalid in (
            {"duration_minutes": 0}, {"duration_minutes": 1441}, {"duration_minutes": True},
            {"time_kind": "exact"}, {"time_kind": "window"}, {"deadline_is_hard": True},
            {"time_kind": "window", "allowed_windows": [{
                "start": "2026-08-01T22:00:00+08:00", "end": "2026-08-01T19:00:00+08:00",
            }]},
            {"time_kind": "exact", "schedule_start": "2026-07-01T08:00:00"},
        ):
            with self.subTest(fields=invalid):
                response, _ = self.llm({"create_tasks": [{"title": "private-title", **invalid}]})
                self.assertEqual(response.status_code, 502)
                self.assertNotIn("private-title", response.text)
