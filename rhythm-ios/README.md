# Rhythm

**AI productivity iOS app that gives a sense of planning first, then gently nudges action.**

## Overview

The three tabs are 搭子 (chat), 任务 (tasks), and 日历 (calendar). Use voice or text in the same chat. Review cards let you check the item type and movement policy before saving. The task list groups tasks by status. The calendar shows timed items and can filter by type. See the [v1.0 system design](../docs/Rhythm%20v1.0.md) and [Buddy guide](../docs/buddy-ios.md) for the current iOS flow.

### Core Principles

1. **Voice-first**: All core actions can be done via voice (create task, adjust schedule, snooze, confirm completion)
2. **Options-first**: The system presents 2-3 choices + custom, never forcing a single path
3. **User-Stated Plan First**: User's own words ("tonight", "tomorrow", "first do X") have highest priority
4. **Preview → Invite**: No command-style reminders; every nudge is grounded in a prior "rhythm preview"
5. **Snooze-first**: Users can snooze/reschedule/skip anytime, without shame

## Requirements

- iOS 26.2 or newer
- Xcode with the iOS 26.2 SDK or newer

## Getting Started

### 1. Clone and Open

```bash
git clone <repository-url>
cd Rhythm/rhythm-ios
open Rhythm.xcodeproj
```

### 2. Configure Backend (Optional)

The app works offline-first. Voice intent parsing calls the Python backend at `RHYTHM_API_URL` and falls back to local parsing if the request fails.

1. Set the environment variable `RHYTHM_API_URL` to your backend URL
2. Or modify `AppConfig.swift` to change the default URL

```swift
// Default: http://localhost:8000
static var apiBaseURL: URL { ... }
```

For the simulator, start the backend from the repo root.

```bash
cd rhythm-backend
uv sync
uv run --env-file .env uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

### 3. Build and Run

1. Select your target device/simulator
2. Build and run (⌘R)
3. Grant microphone and speech recognition permissions when prompted

## Permissions Required

Add these to your Info.plist (Xcode should auto-generate):

```xml
<key>NSMicrophoneUsageDescription</key>
<string>Rhythm uses your microphone for voice input to create tasks hands-free.</string>

<key>NSSpeechRecognitionUsageDescription</key>
<string>Rhythm transcribes your voice to understand what you want to accomplish.</string>
```

## Architecture

### Project Structure

```
Rhythm/
├── RhythmApp.swift             # App entry point
├── Config/
│   └── AppConfig.swift         # Configuration constants
├── Models/                     # SwiftData entities
│   ├── RhythmTask.swift
│   ├── Utterance.swift
│   ├── VoiceIntent.swift
│   ├── BuddyNote.swift
│   ├── Tag.swift
│   ├── TaskScheduleChange.swift
│   ├── EventLog.swift
│   └── Enums/                  # ItemType, MovePolicy, EventOutcome and task enums
├── Services/                   # Business logic
│   ├── SpeechService.swift
│   ├── LLMService.swift
│   ├── ContextBuilder.swift
│   ├── AutoPlanService.swift
│   ├── ProactivePolicy.swift
│   ├── PlanningMemory.swift
│   ├── FeedbackService.swift
│   ├── NotificationScheduler.swift
│   ├── EventLogService.swift
│   └── SyncService.swift
├── ViewModels/                 # MVVM view models
├── Views/                      # SwiftUI views
├── Intents/                    # App Intents for Shortcuts
├── Extensions/                 # Swift extensions
└── Resources/
    └── Copy.swift              # UI copy (gentle tone)
```

### Data Flow

```
Siri / Shortcuts / Action Button → QuickAddIntent → CaptureShortcutRouter
    → BuddyCaptureView → inline dictation via SpeechService → editable draft
Keyboard or AddTaskWithTitleIntent → editable draft
    → Send → local reply for supported queries and reflections
    → Send a scheduling request → LLMService → FastAPI or local parser
    → BuddyCaptureDraft → review type, permission and time
    → confirm → BuddyStore → SwiftData → chat receipt, calendar, reminders and AutoPlan
```

`RhythmTask` stores both item types so existing schedules retain their IDs. `ItemType` selects available actions. `MovePolicy` controls rescheduling.

| Item | Actions | Movement |
| --- | --- | --- |
| Task | Start, pause, complete, skip | Fixed, confirmation required, or automatic with user approval |
| Event | Confirm attendance and end, cancel, restore | Fixed or confirmation required |
| Apple Calendar entry | View and check availability | Read-only |

A local event needs a valid time slot. Confirmed attendance may trigger a reflection. Only tasks contribute to estimates of future work.

### Tech Stack

| Component | Technology |
|-----------|------------|
| UI | SwiftUI |
| Persistence | SwiftData |
| Concurrency | Swift async/await |
| Architecture | MVVM + Services |
| Voice Input | Speech Framework (SFSpeechRecognizer) |
| Notifications | UNUserNotificationCenter |
| Networking | URLSession (REST) |

## Features

### MVP (v0.1)

- [x] Voice Quick Add with planning signal extraction
- [x] Time window selection (2-3 options + custom)
- [x] Tag suggestions and management
- [x] Plan view (day/week/month)
- [x] Tasks view (board + list)
- [x] Snooze with preset options
- [x] Local notifications (preview/start/end)
- [x] Action Button integration via App Intents
- [x] Offline-first with sync hooks
- [x] Event logging for future learning

### Buddy v1.0

- [x] Task and event recognition with review before saving
- [x] Optional Supabase uploads of schedule items and action logs
- [x] On-device notes, reflection, planning preferences and opt-in task estimates
- [ ] Push notifications (APNs)
- [ ] Widget support

## Original MVP assumptions

These describe the early prototype. See the [v1.0 system design](../docs/Rhythm%20v1.0.md) for current defaults, permissions and storage.

1. **Backend API**: Defaults to `http://localhost:8000`. The app works offline with local fallback parsing.

2. **Time Windows**:
   - "Tonight" = 7:00 PM - 10:00 PM today (or tomorrow if past 7 PM)
   - "Tomorrow morning" = 9:00 AM - 12:00 PM tomorrow
   - Default buffer = 15 minutes before/after windows

3. **Morning Preview**: Scheduled for 8:00 AM by default (configurable in Settings)

4. **Tag Normalization**: Lowercase, trimmed, max 20 characters

5. **Snooze Reset**: Snooze counts are preserved for learning (not reset daily)

6. **Voice Input**:
   - Tap the waveform in the chat bar to start dictation. Stop to edit the text before sending.
   - Maximum recording duration: 60 seconds

7. **Offline Mode**: Tasks created offline are marked dirty and sync when connection returns

8. **Data Storage**: Local SwiftData only for MVP; CloudKit disabled

## Testing

Run tests with:

```bash
# Command line
xcodebuild test -scheme Rhythm -destination 'platform=iOS Simulator,name=iPhone 16e'

# Or in Xcode
⌘U
```

### Compare live GPT and device parsing

Start the backend with the project `.env` as described above. Check
`curl http://localhost:8000/health` for the configured model. The health check
only checks configuration. The following optional test sends two synthetic
interview requests to the configured provider and may incur API charges.
Run it from `rhythm-ios` on a test simulator in the Asia/Shanghai time zone.

```bash
TEST_RUNNER_RHYTHM_LIVE_GPT=1 xcodebuild test -scheme Rhythm \
  -destination 'platform=iOS Simulator,name=iPhone 16e' \
  -parallel-testing-enabled NO -only-testing:RhythmTests/LiveInterviewTests
```

Check for four `[Interview]` lines in the console. Each input goes through
`LLMService.parseIntents` and `BuddyCaptureDraft.prepare` twice. The first pass
requires a response tagged `llm`. The second uses a refused loopback connection
on port 1 and requires `ios_fallback` and a network error. Both passes check for
one new fixed interview, an explicit 60 minutes, and the intended local start.
“明晚12点” means midnight after tomorrow evening. A time or action mismatch
fails the check even when the API call succeeded. The test uses text, sends no
existing items, and never confirms a draft. Without the opt-in flag it is skipped.

### Test Coverage

- Time window calculations
- Tag normalization
- Task lifecycle (start/pause/complete/skip/snooze)
- Event attendance, cancellation, reminders and calendar occupancy
- Item recognition, action targeting, movement permissions and legacy data
- Event logging
- Date extensions
- Shortcut delivery, localized Siri phrases, audio session handoff, repeat triggers and recovery

## UI/UX Design

### Design Principles

- **Warm, not cold**: Soft coral/amber palette instead of stark blues
- **Invitational, not commanding**: "Want to start?" not "Start now!"
- **Supportive snooze**: "No worries, let's find another time"

### Typography

- SF Rounded for warmth
- Generous spacing

### Colors

| Name | Use |
|------|-----|
| rhythmCoral | Primary accent |
| rhythmAmber | Secondary/warnings |
| rhythmSage | Calm/"could do" |
| rhythmCream | Light background |
| rhythmCharcoal | Dark background |

## Action Button Integration

On a supported iPhone, open **Settings → Action Button → Shortcut** and choose
Rhythm’s **Quick Add** (语音记录). You can also run this action in Shortcuts or
say “Quick add in Rhythm”, “用 Rhythm 记一件事” or “用 Rhythm 开始语音记录” to Siri.
The [phrase catalog](Rhythm/Resources/AppShortcuts.xcstrings) includes English,
Simplified Chinese and Traditional Chinese. The app currently transcribes Mandarin.
**Add Task** (添加任务) opens a text draft without starting the microphone.

Rhythm opens in the foreground. Unlock if prompted and grant microphone and
speech recognition access. Dictate from the chat input bar and tap Stop
(**说好了**) to return to your editable draft. Send it to review the proposed
items in the chat. Saving a proposed schedule requires confirmation.
Repeated triggers during recording leave the session running. Trigger again after switching to
the keyboard or after an interruption to append to your draft. Returning from
the background alone never restarts recording.

The [simulator tests](RhythmUITests/BuddyShortcutUITests.swift) use simulated
speech. Check Siri recognition, Action Button assignment, lock screen behavior
and real audio capture on an iPhone using the [device checklist](../docs/buddy-ios.md#验证).

Both intents use the [immediate foreground mode](https://developer.apple.com/documentation/appintents/appintent/supportedmodes).
The app keeps the latest launch request in memory until the active chat
accepts it. An unclaimed request expires after 30 seconds. The speech service
uses a recording-only audio session and retries a temporary handoff from Siri
at most twice. The [audio ducking option](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/duckothers)
requires a playback-capable category.

## Backend and sync

`POST /api/v1/parse` returns drafts in `create_tasks` and `update_tasks`. Both arrays keep their historical names for compatibility. Creating an item returns `item_type`, `move_policy`, `needs_confirmation` and `is_interview`. On updates, `item_type` narrows the target. An update cannot grant automatic movement. See the [API contract](../rhythm-backend/README.md).

Optional uploads go directly to Supabase. Existing databases can use the [item metadata migration](../rhythm-backend/migrations/001_item_type_and_move_policy.sql). Without these columns, tasks use the legacy format and events stay pending locally. Attendance and cancellation records, notes, planning preferences and estimate history stay on the device.

## Contributing

1. Follow the existing code style
2. Write tests for new features
3. Keep UI copy in `Copy.swift`
4. Use gentle, invitational language

## License

[Your License Here]

---

Built with ❤️ for gentle productivity.
