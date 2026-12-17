# Rhythm

AI scheduling and productivity assistant — monorepo for iOS client and backend API.

## Product

Rhythm's core differentiator is capturing the user's real-life context through schedule-driven proactive conversation, and cashing it in via the auto-planning engine. See [docs/product-vision.md](docs/product-vision.md) for the full product vision.

[Rhythm v1.0 · 产品定位与 Agent 系统设计](docs/Rhythm%20v1.0.md) describes the current iOS and backend architecture, the on-device agent workflow, and acceptance criteria. See the [Buddy guide](docs/buddy-ios.md) for simulator scenarios.

## Structure

```
Rhythm/
├── docs/            # Product docs
├── rhythm-ios/      # SwiftUI iOS app (Xcode)
└── rhythm-backend/  # FastAPI intent parsing service
```

## rhythm-ios

Voice-first task management app. See [rhythm-ios/README.md](rhythm-ios/README.md) for setup, architecture, and development.

```bash
cd rhythm-ios
open Rhythm.xcodeproj
```

## rhythm-backend

FastAPI turns text into time constraints and task drafts. The iOS app selects relevant task summaries and handles scheduling, confirmed preferences, proactive check-ins and feedback locally. Cloud sync of tasks and activity logs is optional. See [rhythm-backend/README.md](rhythm-backend/README.md) for setup.
