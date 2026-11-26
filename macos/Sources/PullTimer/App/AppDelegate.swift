import AppKit
import Combine
import PullTimerCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = TimerStore()
    private let notifications = NotificationManager()
    private let hotKeyManager = HotKeyManager()
    private let dragOverlay = DragOverlayController()
    private let titlePrompt = TitlePromptPanelController()
    private let alertBanner = AlertBannerController()

    private var statusItem: NSStatusItem!
    private var dragView: StatusBarDragView?
    private var popover: NSPopover!
    private var ticker: Timer?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupStoreCallbacks()
        setupStatusItem()
        setupPopover()
        setupHotKey()
        notifications.requestAuthorizationIfNeeded()

        store.settings.launchAtLogin = LaunchAtLoginManager.isEnabled

        // 0.5s heartbeat keeps menu bar countdown accurate and fires completed timers
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.onTick()
            }
        }
        RunLoop.main.add(ticker!, forMode: .common)

        store.$timers
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshStatusBarTitle()
            }
            .store(in: &cancellables)

        store.$settings
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshStatusBarTitle()
            }
            .store(in: &cancellables)

        refreshStatusBarTitle()
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregister()
        ticker?.invalidate()
    }

    private func setupStoreCallbacks() {
        store.onTimerCompleted = { [weak self] item in
            guard let self else { return }
            self.notifications.notifyTimerCompleted(item, settings: self.store.settings)
            if self.store.settings.persistentAlertBanner {
                self.alertBanner.showAlert(
                    for: item,
                    onSnooze: { [weak self] id, seconds in
                        self?.store.snooze(id: id, by: seconds)
                    },
                    onDismiss: { _ in }
                )
            }
        }

        notifications.onSnoozeRequested = { [weak self] id, seconds in
            self?.alertBanner.dismiss(id: id)
            self?.store.snooze(id: id, by: seconds)
        }
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        if let symbol = NSImage(systemSymbolName: "timer", accessibilityDescription: "PullTimer") {
            symbol.isTemplate = true
            button.image = symbol
            button.imagePosition = .imageLeading
        } else {
            button.title = "⏱"
        }

        let overlay = StatusBarDragView(frame: button.bounds)
        overlay.autoresizingMask = [.width, .height]
        overlay.maxHoursProvider = { [weak self] in
            self?.store.settings.maxDragHours ?? 12
        }
        overlay.hapticsEnabledProvider = { [weak self] in
            self?.store.settings.hapticFeedbackEnabled ?? true
        }
        overlay.onClick = { [weak self] in
            self?.togglePopover()
        }
        overlay.onDragBegan = { [weak self] anchor, cursor, reading in
            self?.popover.performClose(nil)
            self?.dragOverlay.begin(anchorScreenPoint: anchor, currentScreenPoint: cursor, reading: reading)
        }
        overlay.onDragChanged = { [weak self] anchor, cursor, reading in
            self?.dragOverlay.update(anchorScreenPoint: anchor, currentScreenPoint: cursor, reading: reading)
        }
        overlay.onDragEnded = { [weak self] reading, releasePoint in
            guard let self else { return }
            self.dragOverlay.end()
            guard let duration = reading?.duration else { return }
            self.titlePrompt.show(
                near: releasePoint,
                initialDuration: duration,
                onConfirm: { [weak self] title, confirmedDuration in
                    self?.store.addTimer(title: title, duration: confirmedDuration)
                },
                onCancel: {}
            )
        }

        button.addSubview(overlay)
        self.dragView = overlay
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: PopoverView(
                store: store,
                onQuickCreate: { [weak self] seconds in
                    guard let self else { return }
                    self.popover.performClose(nil)
                    let anchor = self.statusButtonAnchorPoint()
                    self.titlePrompt.show(
                        near: NSPoint(x: anchor.x, y: anchor.y - 120),
                        initialDuration: seconds,
                        onConfirm: { [weak self] title, confirmedDuration in
                            self?.store.addTimer(title: title, duration: confirmedDuration)
                        },
                        onCancel: {}
                    )
                },
                onPreviewSound: { [weak self] sound in
                    self?.notifications.playSound(named: sound)
                },
                onLaunchAtLoginChanged: { enabled in
                    LaunchAtLoginManager.setEnabled(enabled)
                },
                onHotKeyToggled: { [weak self] enabled in
                    if enabled {
                        self?.setupHotKey()
                    } else {
                        self?.hotKeyManager.unregister()
                    }
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        )
    }

    private func setupHotKey() {
        guard store.settings.globalShortcutEnabled else {
            hotKeyManager.unregister()
            return
        }
        hotKeyManager.register { [weak self] in
            guard let self else { return }
            let screen = NSScreen.main ?? NSScreen.screens.first
            let center = screen.map { NSPoint(x: $0.visibleFrame.midX, y: $0.visibleFrame.midY + 100) }
                ?? NSPoint(x: 640, y: 500)
            self.titlePrompt.show(
                near: center,
                initialDuration: 300,
                onConfirm: { [weak self] title, duration in
                    self?.store.addTimer(title: title, duration: duration)
                },
                onCancel: {}
            )
        }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    private func statusButtonAnchorPoint() -> NSPoint {
        guard let button = statusItem.button, let window = button.window else {
            return NSPoint(x: 800, y: 700)
        }
        let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
        return NSPoint(x: rect.midX, y: rect.minY)
    }

    private func onTick() {
        store.tick()
        refreshStatusBarTitle()
    }

    private func refreshStatusBarTitle() {
        guard let button = statusItem.button else { return }
        if store.settings.showMenuBarCountdown, let next = store.nextExpiringTimer() {
            let formatted = DurationFormatter.menuBarCountdown(next.remaining())
            let countBadge = store.activeTimers.count > 1 ? " (\(store.activeTimers.count))" : ""
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            ]
            button.attributedTitle = NSAttributedString(string: " \(formatted)\(countBadge)", attributes: attrs)
        } else {
            button.attributedTitle = NSAttributedString(string: "")
            button.title = ""
        }
    }
}
