"""Small deterministic parser for common Chinese and English time expressions."""

import re
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta

from app.models import AllowedWindow, Timing

_NUMBER = r"[0-9零〇一二两三四五六七八九十]{1,4}"
_DURATION = re.compile(
    rf"(?<![0-9])(?:(?:for\s+)?({_NUMBER})\s*(个半小时|个?小时|分钟|刻钟|minutes?\b|mins?\b|hours?\b|hrs?\b)|半小时|half an hour)",
    re.I,
)
_WEEKDAYS = ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday")
_WEEKDAY = (
    r"(?:[下本这]?(?:周|星期|礼拜)[一二三四五六日天]|"
    rf"\b(?:on\s+)?(?:(?:next|this)\s+)?(?:{'|'.join(_WEEKDAYS)})\b)"
)
_DAY = rf"今天|今日|明天|明日|后天|\btoday\b|\btomorrow\b|{_WEEKDAY}"
_EXPLICIT_DAY = rf"{_DAY}|今早|今晚|明早|明晚|\b(?:tonight|this (?:morning|afternoon|evening))\b"
_PERIOD = r"今晚|明晚|今早|明早|凌晨|早上|早晨|上午|中午|下午|晚上|傍晚|\btonight\b|\b(?:this )?(?:morning|afternoon|evening)\b"
_CLOCK = (
    rf"(?<!\d)(?:\d{{1,2}}[:：]\d{{2}}(?:\s*[ap]m\b)?|{_NUMBER}点(?:半|一刻|三刻|{_NUMBER}分?)?|\d{{1,2}}\s*[ap]m\b)"
)
_WHEN = rf"(?:(?:{_DAY})\s*)?(?:(?:{_PERIOD})\s*)?(?:{_CLOCK})"
_DEADLINE = re.compile(
    rf"(?P<hard>必须|务必|最晚|截止到?|不得晚于|must (?:finish )?by\b)?"
    rf"(?P<soft>尽量|希望|争取|by\b)?(?:在|于)?\s*(?P<when>{_WHEN})\s*(?P<before>之?前|为止)?",
    re.I,
)


def _number(raw: str) -> int:
    digits = raw.translate(str.maketrans("零〇一二两三四五六七八九", "001223456789"))
    if digits.isdigit():
        return int(digits)
    high, _, low = digits.partition("十")
    if (high and not high.isdigit()) or (low and not low.isdigit()):
        return -1
    return int(high or 1) * 10 + int(low or 0)


def _take_duration(text: str) -> tuple[str, int | None]:
    match = _DURATION.search(text)
    if not match:
        return text, None
    minutes = 30
    if match[1]:
        count, unit = _number(match[1]), match[2].lower()
        if unit == "刻钟":
            minutes = count * 15
        elif "小时" in unit or unit.startswith("h"):
            minutes = count * 60 + (30 if "半" in unit else 0)
        else:
            minutes = count
    if not 1 <= minutes <= 1440:
        return text, None
    return text[:match.start()] + text[match.end():], minutes


def _day_and_period(text: str, now: datetime) -> tuple[datetime, int, int]:
    tomorrow = re.search(r"明天|明日|明早|明晚|\btomorrow\b", text, re.I)
    offset = 2 if "后天" in text else int(bool(tomorrow))
    weekday = re.search(_WEEKDAY, text, re.I)
    if weekday:
        label = weekday[0].lower()
        index = "一二三四五六日".find(label[-1].replace("天", "日"))
        if index == -1:
            index = _WEEKDAYS.index(label.split()[-1])
        offset = index - now.weekday()
        if offset < 0 or label.startswith("下") or "next " in label:
            offset += 7
    day = now.replace(hour=0, minute=0, second=0, microsecond=0) + timedelta(days=offset)
    if re.search(r"今晚|明晚|晚上|傍晚|evening|tonight", text, re.I):
        return day, 19, 22
    if re.search(r"下午|afternoon", text, re.I):
        return day, 13, 17
    if re.search(r"早上|早晨|上午|今早|明早|morning", text, re.I):
        return day, 9, 12
    if "中午" in text:
        return day, 12, 14
    if "凌晨" in text:
        return day, 0, 6
    return day, 0, 24


def _timestamp(text: str, now: datetime, inherit_pm: bool = False) -> datetime | None:
    clock = re.search(_CLOCK, text, re.I)
    if not clock:
        return None
    day, begin, _ = _day_and_period(text, now)
    token = clock[0].lower().replace("：", ":")
    parts = re.split("[:点]", re.sub(r"\s*[ap]m$", "", token))
    hour = _number(parts[0])
    mins = parts[1].removesuffix("分") if len(parts) > 1 else ""
    minute = {"": 0, "半": 30, "一刻": 15, "三刻": 45}.get(mins)
    if minute is None:
        minute = _number(mins)
    if token.endswith(("am", "pm")):
        if not 1 <= hour <= 12:
            return None
        hour = hour % 12 + (12 if token.endswith("pm") else 0)
    elif hour == 12 and (begin == 9 or "凌晨" in text):
        hour = 0
    elif 0 < hour < 12 and (begin > 12 or (begin == 12 and hour <= 3) or (inherit_pm and "点" in token)):
        hour += 12
    if not 0 <= hour < 24 or not 0 <= minute < 60:
        return None
    value = day.replace(hour=hour, minute=minute)
    # A nonexistent local time across a spring DST change must not silently shift.
    return value if value.astimezone(UTC).astimezone(value.tzinfo) == value else None


@dataclass
class ParsedTiming:
    title: str
    timing: Timing
    start: datetime | None = None
    description: str | None = None


def parse_timing(text: str, now: datetime, previous: datetime | None = None) -> ParsedTiming:
    deadline = None
    hard = False
    for due in _DEADLINE.finditer(text):
        if not (due["before"] or due["hard"] or due["soft"] == "by"):
            continue
        deadline = _timestamp(due["when"], now)
        if deadline:
            hard = bool(due["hard"] or re.search("必须|务必|最晚|截止|不得晚于", text))
            text = text[:due.start()] + text[due.end():]
            text = re.sub(r"必须|务必|最晚|截止|不得晚于", "", text)
            break

    if deadline is None:
        # “周五之前交作业” sets a boundary, not a slot on Friday.
        before = re.search(rf"(?:必须|务必|最晚)?(?:在)?(?P<day>{_WEEKDAY})之?前", text)
        if before:
            deadline, _, _ = _day_and_period(before["day"], now)
            hard = bool(re.search(r"必须|务必|最晚", before[0]))
            text = text[:before.start()] + text[before.end():]

    relative = re.search(rf"(?:{_DURATION.pattern})\s*(?:以|之)?后|\bin\s+(?:{_DURATION.pattern})", text, re.I)
    if relative:
        _, delay = _take_duration(relative[0])
        if delay:
            text, duration = _take_duration(text[:relative.start()] + text[relative.end():])
            anchor = now.astimezone(UTC).replace(second=0, microsecond=0)
            start = (anchor + timedelta(minutes=delay)).astimezone(now.tzinfo)
            timing = Timing(time_kind="exact", duration_minutes=duration, deadline=deadline, deadline_is_hard=hard)
            return ParsedTiming(text, timing, start, relative[0])

    text, duration = _take_duration(text)
    timing = Timing(time_kind="unscheduled", duration_minutes=duration, deadline=deadline, deadline_is_hard=hard)
    # “明天下午三点面试，然后五点写周报” shares tomorrow and PM. A new
    # day resets both. Explicit periods, AM/PM and 24-hour clocks win.
    inherit_pm = False
    if previous and not re.search(_EXPLICIT_DAY, text, re.I):
        now = previous
        inherit_pm = previous.hour >= 12 and not re.search(_PERIOD, text, re.I)

    appointment = re.search(
        rf"(?P<start>{_CLOCK})\s*(?:到|至|[-–]|to)\s*(?P<end>{_CLOCK})(?P<within>之间|之内)?",
        text, re.I,
    )
    if appointment:
        day = " ".join(re.findall(rf"{_DAY}|{_PERIOD}", text, re.I))
        start = _timestamp(day + " " + appointment["start"], now, inherit_pm)
        end = _timestamp(day + " " + appointment["end"], now, inherit_pm)
        if not start or not end or end <= start:
            return ParsedTiming(text, timing)
        length = int((end.astimezone(UTC) - start.astimezone(UTC)).total_seconds() / 60)
        title = text[:appointment.start()] + text[appointment.end():]
        title = re.sub(rf"{_DAY}|{_PERIOD}", "", title, flags=re.I)
        if appointment["within"] or duration or "between" in text.lower():
            timing.time_kind = "window"
            timing.allowed_windows = [AllowedWindow(start=start, end=end)]
            return ParsedTiming(title, timing, description=appointment[0])
        if 1 <= length <= 1440:
            timing.time_kind = "exact"
            timing.duration_minutes = length
            return ParsedTiming(title, timing, start, appointment[0])
        return ParsedTiming(text, timing)

    when = re.search(_CLOCK, text, re.I)
    if when:
        start = _timestamp(text, now, inherit_pm)
        if not start:
            return ParsedTiming(text, timing)
        # Approximate times carry no invented range or pinning authority.
        fuzzy = "左右" in text or "around" in text.lower()
        timing.time_kind = None if fuzzy else "exact"
        title = re.sub(rf"{_DAY}|{_PERIOD}", "", text, flags=re.I)
        title = re.sub(rf"(?:在|\bat\s+)?(?:{_CLOCK})", "", title, count=1, flags=re.I)
        title = re.sub(r"左右|\baround\s*", "", title, flags=re.I)
        return ParsedTiming(title, timing, start, when[0])

    words = re.findall(rf"{_DAY}|{_PERIOD}", text, re.I)
    if not words:
        return ParsedTiming(text, timing)
    day, begin, finish = _day_and_period(text, now)
    window = AllowedWindow(start=day + timedelta(hours=begin), end=day + timedelta(hours=finish))
    timing.time_kind = "window"
    timing.allowed_windows = [window]
    title = re.sub(rf"{_DAY}|{_PERIOD}", "", text, flags=re.I)
    return ParsedTiming(title, timing, description=" ".join(words))
