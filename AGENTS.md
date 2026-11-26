# AGENTS.md — PullTimer

## Overview

**PullTimer** is a free, open-source alternative to Gestimer for **macOS** and **Windows** featuring a physics-inspired elastic pull-down gesture to create quick timers and reminders, live menu bar / tray countdowns, multiple concurrent timers, haptic feedback, custom alert sounds, persistent alert banners, launch at login, and a global keyboard shortcut (`⌘⇧G` / `Ctrl+Shift+G`).

## Tech Stack & Requirements

- **macOS (`macos/`)**: Swift `6.0` (SwiftPM), SwiftUI + AppKit (`NSStatusItem`, `NSPopover`, `NSPanel`, Core Graphics overlay, `UNUserNotificationCenter`, `SMAppService`, Carbon `RegisterEventHotKey`), macOS `14.0+` (`LSUIElement = true`).
- **Windows (`windows/`)**: C# / `.NET 11` (`net11.0` for `PullTimer.Core`, `net11.0-windows10.0.19041.0` for `PullTimer.App`), WinUI 3 (`Microsoft.WindowsAppSDK 2.7.0`, unpackaged self-contained), Win32 `Shell_NotifyIcon`, `RegisterHotKey`, Registry `Run` startup.
- **Tests**: Swift `PullTimerSelfTest` CLI runner + `PullTimerCoreTests` (XCTest); .NET `PullTimer.Core.Tests` (xUnit).

## Development & Commands

```bash
# macOS — run self-tests, build release, and bundle macos/dist/PullTimer.app
./scripts/bundle-macos.sh
open macos/dist/PullTimer.app

# macOS — debug build & self-test only
cd macos && swift run PullTimerSelfTest && swift build
```

```powershell
# Windows (PowerShell 7) — test and build
./scripts/build-windows.ps1 -Configuration Release -Platform x64
```

## Conventions & Gotchas

- **CommandLineTools-Only macOS Builds**: Avoid SwiftUI `@State` macro in macOS views when building with CommandLineTools-only SDKs (macOS 27.2 CLT lacks `SwiftUIMacros`); use `@ObservedObject` view models instead.
- **Cross-Platform Engine Parity**: `DragDurationMapper` and `TimerStore` are implemented in both Swift (`macos/Sources/PullTimerCore/`) and C# (`windows/src/PullTimer.Core/`). Keep the elastic curve bands (`22`, `140`, `280`, `460`, `660` pt/DIPs) and timer state transitions aligned.
- **Bundled vs Unbundled macOS Notifications**: `NotificationManager` guards `UNUserNotificationCenter` calls behind a `.app` bundle check so `swift run PullTimer` never crashes during development.
