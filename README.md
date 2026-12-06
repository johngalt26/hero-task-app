# Hero Task

Speak what you need to do and an AI turns it into a structured task plan, with priorities, time estimates and deadlines. A native SwiftUI app for iOS and macOS with a menu bar quick-capture, a daily "Today" view, Apple Reminders / Calendar export and a built-in focus timer.

## Features

- **Voice capture** with Apple's on-device speech recognition (default locale `vi-VN`, switchable to `en-US` in `VoicePlan/Config.swift`)
- **AI planning**: the transcript is sent to a model that returns a JSON plan (title, tasks, priority, estimated minutes, due date, notes)
- **Pluggable generators**: local Claude CLI bridge (no API key), Anthropic API, or OpenAI API, selectable in Settings
- **Today view, recurrence and notifications**, reflect / stats screen
- **Focus timer** sessions per task
- **EventKit export** to Apple Reminders and Calendar
- **macOS menu bar** capture window
- Local storage with SwiftData; optional iCloud (CloudKit) sync

## Stack

Swift, SwiftUI, SwiftData, Speech framework, EventKit, XcodeGen, a small Node.js script for the local Claude CLI bridge.

## Run

Requires Xcode 15+, iOS 17+ / macOS 14+, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
git clone https://github.com/johngalt26/hero-task-app.git
cd hero-task-app
xcodegen generate
open VoicePlan.xcodeproj
```

In Xcode choose your own signing team under *Signing & Capabilities*. The placeholder bundle identifier is `com.example.VoicePlan`; change it, and the iCloud container in `project.yml`, to your own if you want sync.

Choose how plans are generated:

1. **Local bridge (no API key)**: needs the `claude` CLI installed and logged in. Run `./scripts/start-bridge.sh` (serves `http://localhost:8787`) and keep `useClaudeCLIBridge = true` in `VoicePlan/Config.swift`.
2. **API key**: set `useClaudeCLIBridge = false` and paste a key in the in-app Settings screen (or in `Config.swift` locally, never commit it).

The app asks for Microphone, Speech Recognition, Reminders and Calendar permissions on first use.

## Security note

In API mode the key lives on the client device. This is meant for personal use; put a backend proxy in front before distributing the app.

## License

MIT, see [LICENSE](LICENSE).
