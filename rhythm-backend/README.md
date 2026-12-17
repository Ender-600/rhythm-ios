# Rhythm intent service

FastAPI turns commands into task and event drafts for the [Rhythm iOS app](../rhythm-ios).
The device resolves targets, checks availability and permissions, and commits changes.
Memory, personal planning rules and feedback records stay on the device.
See [Rhythm v1.0](../docs/Rhythm%20v1.0.md) for the architecture.

## Local setup

From the repository root, run the following to try the deterministic parser.

```sh
cd rhythm-backend
uv sync --locked
uv run uvicorn app.main:app --reload --port 8000
```

To enable an OpenAI-compatible provider, copy `.env.example` to a new `.env`,
set `OPENAI_API_KEY`, and optionally set `OPENAI_BASE_URL` and `LLM_MODEL`.
Keep the file private. Start the service with
`uv run --env-file .env uvicorn app.main:app --reload --port 8000`.

The default model is [GPT-6 Luna](https://developers.openai.com/api/docs/models/gpt-6-luna).
If you already have an `.env`, set `LLM_MODEL=gpt-6-luna` and restart the service.
Rhythm requests JSON through Chat Completions with `reasoning_effort=none` for
low latency. For Luna, `LLM_MAX_TOKENS` sets `max_completion_tokens` (default
1000) and the request omits `temperature`. Other configured model IDs retain
the legacy `max_tokens` and `LLM_TEMPERATURE` settings.

## API

`GET /health` reports service status, whether a provider is configured, and the model name.
`POST /api/v1/parse` accepts one utterance and returns arrays of creation and update intents.
The complete schema is available at `/docs` on the development server.

```sh
curl http://localhost:8000/api/v1/parse \
  -H 'Content-Type: application/json' \
  -d '{"utterance":"今晚看书半小时","timezone":"Asia/Shanghai","local_time":"2026-12-31T07:00:00Z"}'
```

Without a configured key the response for that request is

```json
{
  "create_tasks": [{
    "title": "看书",
    "item_type": "task",
    "move_policy": "proposeOnly",
    "needs_confirmation": false,
    "is_interview": false,
    "time_kind": "window",
    "allowed_windows": [{"start": "2026-12-31T19:00:00+08:00", "end": "2026-12-31T22:00:00+08:00"}],
    "duration_minutes": 30,
    "schedule_description": "今晚",
    "schedule_start": "2026-12-31T19:00:00+08:00",
    "schedule_end": "2026-12-31T19:30:00+08:00",
    "is_flexible": true,
    "deadline": null,
    "deadline_is_hard": false,
    "priority": "normal",
    "note": null
  }],
  "update_tasks": [],
  "source": "backend_fallback",
  "confidence": 0.45
}
```

### Item type and permissions

The existing `create_tasks` and `update_tasks` arrays carry both types for backward
compatibility. Each creation has its own type, timing and suggested move policy.

| Example | `item_type` | `move_policy` | `needs_confirmation` |
| --- | --- | --- | --- |
| 明天下午三点面试 | event | fixed | false |
| 明天下午三点写周报 | task | fixed | false |
| 明天准备面试 | task | proposeOnly | false |
| 明天下午三点开会，时间可以调整 | event | proposeOnly | false |
| 周五晚上和朋友吃饭 | event | fixed | true |
| 明天下午三点小王 | task | fixed | true |

- A task describes work to complete. An event describes an occurrence to attend.
  `is_interview` applies only to an interview event. Preparing or writing notes is work.
- Every draft is reviewed before saving. `needs_confirmation` asks the client to
  clarify an uncertain type or confirm an event start when only a window or no time was given.
- `fixed` protects a slot. `proposeOnly` permits suggestions subject to approval.
  Only the device can grant `automatic`. If a provider suggests it, the API returns
  a conservative default and requires confirmation. Older provider responses without
  type or policy use the same defaults as the deterministic parser.
- On updates, optional `item_type` filters the original target. An update never
  changes the target's type or move permission. Legacy action names remain in use.
  For example, “把面试改到明天下午三点” gives `task_rescheduled` with `item_type` set
  to `event`. The device verifies eligibility and asks for confirmation.

### Time contract

- `timezone` is an IANA name (default UTC). Optional `local_time` is an ISO 8601 instant with an explicit UTC offset, converted to that zone. Without it the server clock is used.
- Creation and rescheduling share `time_kind`, `allowed_windows`, `duration_minutes`, `deadline` and `deadline_is_hard`. A window is a positive, half-open range. A `window` intent has one or more such ranges. An `exact` appointment has a specified start. An `unscheduled` task may have an effort estimate or deadline without a slot. A missing or null kind preserves ambiguous legacy data for review.
- `duration_minutes` is explicit effort in whole minutes from 1 to 1440, or null for unknown effort. Only an exact appointment may derive effort from both endpoints. A delay uses `snooze_duration` in minutes and preserves task effort.
- `deadline_is_hard` defaults to false. A binding deadline requires an explicit timestamp. For example, “必须在明天下午五点前交周报” supplies a hard deadline without a start.
- `schedule_start` / `schedule_end` and `new_schedule_start` / `new_schedule_end` remain available for older clients. For a window they describe a provisional slot when one fits. The client must intersect the allowed windows with real availability. `is_flexible` never grants permission to move an appointment.
- For updates `time_reference` filters the original target. “把跑步改到明早” puts tomorrow morning in `allowed_windows` and leaves the original time filter empty.

### Data and errors

The optional `existing_tasks` list may contain up to 20 item summaries. Send only relevant candidates.
The parser forwards the utterance and, when supplied, title, `item_type`, `move_policy`, status, priority, window start and end
to a configured provider as user data. Other fields such as private notes and identifiers are excluded.
The rule parser supports common Chinese and English day parts, times, durations and actions.
It does not consult calendars. Review all draft results before applying them.

Malformed requests return HTTP 422. A configured provider failure or invalid provider draft returns
HTTP 502 so the client can switch to local recognition. Provider response bodies are excluded from errors.

## Optional Supabase migration

The iOS app uploads directly to Supabase when the user enables sync. FastAPI parsing works independently.
For an existing `public.tasks` table, apply [the item migration](migrations/001_item_type_and_move_policy.sql)
to enable uploads with nullable `item_type` and `move_policy`. The migration keeps existing rows and access
policies. Old rows acquire metadata the next time the app uploads changes to them.

The client checks column availability before uploading changed items. On a missing-column response it
continues uploading tasks in the old format and keeps events pending locally. Other failures are reported
for retry. Event attendance, cancellation, reflection notes and preference records stay on the device.
The existing `event_logs` table contains action logs.

## Offline tests

From `rhythm-backend`, run `uv run --offline python -m unittest discover -s tests -v` after setup.
Tests exercise the ASGI API with fixed clocks and mock provider responses.
