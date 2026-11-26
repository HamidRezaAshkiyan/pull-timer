<p align="center">
  <img src="./assets/icon-1024.png" width="128" height="128" alt="PullTimer App Icon" />
</p>

# PullTimer

**PullTimer** is a free, open-source, lightweight alternative to [Gestimer](https://maddin.io/gestimer/) for **macOS** and **Windows**.

Pull straight down from the menu bar icon (macOS) or floating pull handle (Windows) to stretch an elastic rubber band and set quick timers & reminders in a single fluid gesture.

## Features

- **Elastic Drag-to-Set Gesture** — Click and drag downward from the menu bar icon (macOS) or floating pull handle (Windows). The further you pull, the longer the duration (non-linear scaling: 1-min steps up to 15m, 5-min steps up to 1h, 15-min steps up to 6h, 30-min steps up to 24h).
- **Quick Title Popover** — Release to immediately enter a reminder title right where your cursor is (`Return` to start, `Option+Return` / `Shift+Enter` for multi-line titles, `Esc` to cancel, plus `-1m` / `+1m` / `+5m` quick-adjust buttons).
- **Live Menu Bar & Tray Countdown** — Track the next expiring timer right in your menu bar (plus active timer count badge).
- **Multiple Concurrent Timers** — Run as many timers simultaneously as you need, with pause/resume, `+5m` snooze, restart, and automatic JSON state persistence.
- **Haptic Feedback & Custom Sounds** — Subtle haptic ticks on every snapped duration step (macOS) and selectable alert sounds with preview.
- **Persistent Alert Banners** — Always-on-top alert banners with `+5m` / `+10m` snooze and dismiss so you never miss a timer, alongside native OS notifications.
- **Global Shortcut & Launch at Login** — Press `⌘⇧G` (macOS) or `Ctrl+Shift+G` (Windows) anywhere to open a quick timer, and toggle Launch at Login in Settings.

## Quick Start

### macOS (macOS 14+, Swift 6)

```bash
# Run core self-tests & build + package macos/dist/PullTimer.app
./scripts/bundle-macos.sh

# Launch the menu bar app
open macos/dist/PullTimer.app
```

> **Tip:** PullTimer runs in the menu bar (`LSUIElement = true`) with no Dock icon. Click the timer icon to view active timers/settings, or **click-and-drag straight down** from the icon to set a timer.

### Windows (Windows 10/11, .NET 11 + WinUI 3)

```powershell
# Run core xUnit tests and build PullTimer.App (x64 or ARM64)
./scripts/build-windows.ps1 -Configuration Release -Platform x64
```

## Architecture

- `macos/` — Native Swift 6 package (`PullTimerCore`, `PullTimer`, `PullTimerSelfTest`, `PullTimerCoreTests`) using SwiftUI + AppKit (`NSStatusItem`, `NSPanel`, Core Graphics elastic cord overlay, Carbon `RegisterEventHotKey`, `SMAppService`, `UNUserNotificationCenter`).
- `windows/` — Native C# / `.NET 11` solution (`PullTimer.Core`, `PullTimer.App`, `PullTimer.Core.Tests`) using WinUI 3 (`MicaBackdrop`, always-on-top `PullHandleWindow`, Win32 `Shell_NotifyIcon`, `RegisterHotKey`, Registry startup, and `AppNotificationManager`).

## License

MIT — see [LICENSE](./LICENSE).
