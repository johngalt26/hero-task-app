# Hero Task

Speak what you need to do and an AI turns it into a structured task plan, with priorities, time estimates and deadlines. A native SwiftUI app for iOS and macOS with a menu bar quick-capture, a daily "Today" view, Apple Reminders / Calendar export and a built-in focus timer.

> **Naming:** the public app name is **Hero Task**, but the Xcode target, source folder (`VoicePlan/`), bundle ID placeholder and some CLI bits are still named **VoicePlan**. They are the same app.
>
> **Language:** the UI is **Vietnamese-first** (labels, prompts and the default speech locale `vi-VN`). This README is in English.

## Features

- **Voice capture** with Apple's on-device speech recognition (default locale `vi-VN`, switchable to `en-US` in `VoicePlan/Config.swift`)
- **AI planning**: the transcript is sent to a model that returns a JSON plan (title, tasks, priority, estimated minutes, due date, notes)
- **Pluggable generators**: local Claude CLI (no API key), Anthropic API, or OpenAI API
- **Today view** of the day's tasks
- **Focus timer** sessions per task, with an end-of-session notification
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

How plans are generated:

- **iOS**: always via the local Claude CLI bridge. Needs the `claude` CLI installed and logged in on your Mac. Run `./scripts/start-bridge.sh` (serves `http://127.0.0.1:8787`). See [Claude CLI bridge](#claude-cli-bridge) below.
- **macOS**: if an OpenAI or Anthropic key is set in the in-app **Settings → API** screen, that provider is used. Otherwise the app runs the `claude` CLI directly (no bridge needed).

API keys are entered **only** in the in-app Settings screen and stored locally on the device (AppStorage / UserDefaults). Do not paste keys into `VoicePlan/Config.swift`: it is tracked by git, and `Config.claudeAPIKey` should stay empty.

The app asks for Microphone, Speech Recognition, Reminders and Calendar permissions on first use.

## Claude CLI bridge

`scripts/claude-bridge.mjs` is a tiny HTTP server that forwards transcripts to `claude -p`.

**By default it listens on `127.0.0.1` only (localhost-only).** That works for the iOS Simulator on the same Mac. A physical iPhone **cannot** reach the default bridge: changing `Config.bridgeURL` to your Mac's LAN IP is not enough.

Optional LAN mode for a physical device:

```bash
HOST=<your-mac-lan-ip> BRIDGE_TOKEN=<long-random-string> ./scripts/start-bridge.sh
```

- If `HOST` is anything other than `127.0.0.1` / `localhost` / `::1`, `BRIDGE_TOKEN` is required. The bridge refuses to start without it, so it never listens on `0.0.0.0` or a LAN address unauthenticated.
- When `BRIDGE_TOKEN` is set, every request must send `Authorization: Bearer <token>`; others get `401`.
- In the app, set `Config.bridgeURL` to `http://<your-mac-lan-ip>:8787` and enter the same token in **Settings → API → Claude bridge token** (iOS only, stored locally).
- Anyone with the token can run Claude prompts on your account, and traffic is plain HTTP. Use it only on a network you trust.

## Security notes

- In API mode the key lives on the client device. This is meant for personal use; put a backend proxy in front before distributing the app.
- The macOS build is **not App-Sandboxed**: `DirectCLIGenerator` launches a login shell (`/bin/zsh -l`) to find and run the `claude` CLI, which the sandbox would block.

## License

MIT, see [LICENSE](LICENSE).
