from datetime import UTC, datetime, timedelta
from typing import Annotated, Literal, Self
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from pydantic import (
    AwareDatetime, BaseModel, BeforeValidator, Field, StrictBool, StringConstraints,
    field_validator, model_validator,
)

from app.item_intent import ItemType, MovePolicy, infer_type, is_interview


def _require_timestamp(value: object) -> object:
    # A numeric value must not silently become an epoch date.
    if not isinstance(value, datetime) and not (isinstance(value, str) and "T" in value):
        raise ValueError("Expected an ISO 8601 timestamp with a UTC offset")
    return value


Timestamp = Annotated[AwareDatetime, BeforeValidator(_require_timestamp)]
NonBlank = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1)]
Minutes = Annotated[int, Field(strict=True, ge=1, le=1440)]


class ExistingTask(BaseModel):
    title: str
    item_type: ItemType | None = None
    move_policy: MovePolicy | None = None
    status: str | None = None
    priority: str | None = None
    window_start: str | None = None
    window_end: str | None = None


class ParseRequest(BaseModel):
    utterance: NonBlank
    existing_tasks: list[ExistingTask] = Field(default_factory=list, max_length=20)
    timezone: str = "UTC"
    local_time: Timestamp | None = None

    @field_validator("timezone")
    @classmethod
    def check_timezone(cls, value: str) -> str:
        try:
            ZoneInfo(value)
        except (ZoneInfoNotFoundError, ValueError) as error:
            raise ValueError("Unknown IANA time zone") from error
        return value

    @field_validator("local_time")
    @classmethod
    def check_clock(cls, value: datetime | None) -> datetime | None:
        if value and value.year in (1, 9999):
            raise ValueError("local_time is outside the supported calendar")
        return value

    def now(self) -> datetime:
        zone = ZoneInfo(self.timezone)
        return self.local_time.astimezone(zone) if self.local_time else datetime.now(zone)


class AllowedWindow(BaseModel):
    start: Timestamp
    end: Timestamp

    @model_validator(mode="after")
    def check_order(self) -> Self:
        if self.start.astimezone(UTC) >= self.end.astimezone(UTC):
            raise ValueError("An allowed window must have positive length")
        return self


class Timing(BaseModel):
    """A task's permitted range is independent of the effort it needs."""

    time_kind: Literal["window", "exact", "unscheduled"] | None = None
    allowed_windows: list[AllowedWindow] = Field(default_factory=list)
    duration_minutes: Minutes | None = None
    deadline: Timestamp | None = None
    deadline_is_hard: bool = False

    def draft(
        self, start: datetime | None, end: datetime | None
    ) -> tuple[datetime | None, datetime | None]:
        if self.deadline_is_hard and not self.deadline:
            raise ValueError("A hard deadline requires a timestamp")
        if self.time_kind is None and self.allowed_windows:
            self.time_kind = "window"
        if self.time_kind == "window":
            if not self.allowed_windows:
                raise ValueError("A flexible time window requires allowed_windows")
            # Old apps read the legacy start/end as a single appointment. Never
            # send the entire allowed range as if it were the task's duration.
            for window in self.allowed_windows:
                candidate = window.start.astimezone(UTC)
                until = window.end.astimezone(UTC)
                if self.deadline_is_hard and self.deadline:
                    until = min(until, self.deadline.astimezone(UTC))
                if candidate >= until:
                    continue
                # Preserve 09:00 as the legacy suggestion for an entire calendar day.
                # The real constraints are still the full local date.
                if (
                    window.start.time() == window.end.time() == datetime.min.time()
                    and window.end.date() - window.start.date() == timedelta(days=1)
                ):
                    morning = window.start.replace(hour=9).astimezone(UTC)
                    if morning < until and morning + timedelta(minutes=self.duration_minutes or 0) <= until:
                        candidate = morning
                proposed = candidate + timedelta(minutes=self.duration_minutes or 0)
                if proposed <= until:
                    return (
                        candidate.astimezone(window.start.tzinfo),
                        proposed.astimezone(window.start.tzinfo) if self.duration_minutes else None,
                    )
            return None, None

        if self.allowed_windows:
            raise ValueError("Only window intents can specify allowed_windows")
        if self.time_kind == "unscheduled" and (start or end):
            raise ValueError("An unscheduled task cannot specify a slot")
        if not start and (end or self.time_kind == "exact"):
            raise ValueError("A scheduled appointment needs a start")
        if start and end:
            length = end.astimezone(UTC) - start.astimezone(UTC)
            if length <= timedelta(0):
                raise ValueError("Invalid appointment range")
            if self.time_kind == "exact":
                minutes, remainder = divmod(length, timedelta(minutes=1))
                if remainder or minutes > 1440 or self.duration_minutes not in (None, minutes):
                    raise ValueError("Inconsistent appointment duration")
                self.duration_minutes = minutes
        if start and not end and self.time_kind == "exact" and self.duration_minutes:
            finish = start.astimezone(UTC) + timedelta(minutes=self.duration_minutes)
            end = finish.astimezone(start.tzinfo)
        return start, end


class CreateTask(Timing):
    title: NonBlank
    item_type: ItemType = "task"
    move_policy: MovePolicy = "proposeOnly"
    needs_confirmation: StrictBool = False
    is_interview: StrictBool = False
    schedule_description: str | None = None
    schedule_start: Timestamp | None = None
    schedule_end: Timestamp | None = None
    priority: Literal["urgent", "normal", "low"] = "normal"
    note: str | None = None
    is_flexible: bool = True

    @model_validator(mode="after")
    def apply_timing(self) -> Self:
        self.schedule_start, self.schedule_end = self.draft(self.schedule_start, self.schedule_end)
        if self.time_kind:
            self.is_flexible = self.time_kind != "exact"

        # Older providers only supply a title and timing. Do not derive type from
        # the presence of a clock, or infer consent from a flexible time window.
        if "item_type" not in self.model_fields_set:
            inferred = infer_type(self.title)
            self.item_type = inferred or "task"
            if not inferred:
                self.needs_confirmation = True
        exact = self.time_kind == "exact" or (self.schedule_start is not None and not self.is_flexible)
        if self.item_type == "event" and not exact:
            self.needs_confirmation = True
        if "is_interview" not in self.model_fields_set:
            self.is_interview = self.item_type == "event" and is_interview(self.title)
        elif self.item_type == "task" and self.is_interview:
            self.is_interview = False
            self.needs_confirmation = True
        if "move_policy" not in self.model_fields_set or self.move_policy == "automatic":
            # Only explicit client-side consent can authorize an automatic move.
            if self.move_policy == "automatic":
                self.needs_confirmation = True
            self.move_policy = "fixed" if self.item_type == "event" or exact else "proposeOnly"
        return self


class UpdateTask(Timing):
    # This filters the current item. No type change or permission change is allowed.
    item_type: ItemType | None = None
    action: Literal[
        "task_started",
        "task_paused",
        "task_resumed",
        "task_completed",
        "task_skipped",
        "task_deleted",
        "task_snoozed",
        "task_rescheduled",
    ]
    target_description: NonBlank
    title_keywords: list[str] | None = None
    time_reference: str | None = None
    status_filter: Literal["not_started", "in_progress", "done"] | None = None
    is_multiple: bool = False
    snooze_duration: Minutes | None = None
    snooze_until: Timestamp | None = None
    new_schedule_description: str | None = None
    new_schedule_start: Timestamp | None = None
    new_schedule_end: Timestamp | None = None
    reason: str | None = None

    @model_validator(mode="after")
    def apply_timing(self) -> Self:
        if self.item_type is None:
            self.item_type = infer_type(self.target_description)
        if self.action == "task_snoozed" and self.duration_minutes is not None:
            raise ValueError("A snooze cannot change task effort")
        self.new_schedule_start, self.new_schedule_end = self.draft(
            self.new_schedule_start, self.new_schedule_end
        )
        return self


class ParseResponse(BaseModel):
    create_tasks: list[CreateTask] = Field(default_factory=list)
    update_tasks: list[UpdateTask] = Field(default_factory=list)
    confidence: float = Field(ge=0, le=1)
    source: Literal["llm", "backend_fallback"] = "llm"
