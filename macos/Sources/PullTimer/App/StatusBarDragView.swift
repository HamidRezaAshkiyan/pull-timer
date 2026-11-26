import AppKit
import PullTimerCore

/// Monitors left/right mouse-down directly on the `NSStatusItem` window and tracks
/// elastic pull-down drags at 120Hz using `NSEvent.mouseLocation` and
/// `NSEvent.pressedMouseButtons`. This avoids `NSStatusBarButton` swallowing drags
/// or losing `leftMouseDragged`/`leftMouseUp` events when the pointer leaves the menu bar.
@MainActor
final class StatusBarDragTracker {
    var maxHoursProvider: () -> Int = { 12 }
    var hapticsEnabledProvider: () -> Bool = { true }

    var onClick: (() -> Void)?
    var onDragBegan: ((NSPoint, NSPoint, DragReading) -> Void)?
    var onDragChanged: ((NSPoint, NSPoint, DragReading) -> Void)?
    var onDragEnded: ((DragReading?, NSPoint) -> Void)?

    private weak var statusButton: NSStatusBarButton?
    private var mouseDownMonitor: Any?
    private var keyDownMonitor: Any?
    private var pollTimer: Timer?

    private var isTracking = false
    private var didStartDrag = false
    private var anchorPoint: NSPoint = .zero
    private var mouseDownScreenPoint: NSPoint = .zero
    private var lastSnappedDuration: TimeInterval?
    private var latestReading = DragReading(duration: nil, tension: 0)

    private let dragActivationThreshold: CGFloat = 10.0

    func attach(to button: NSStatusBarButton) {
        detach()
        self.statusButton = button

        mouseDownMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, let button = self.statusButton, let statusWindow = button.window else {
                return event
            }
            guard event.window === statusWindow else {
                return event
            }

            if event.type == .rightMouseDown {
                self.onClick?()
                return nil
            }

            self.beginTracking(button: button, statusWindow: statusWindow)
            return nil // Consume so NSStatusBarButton does not run its own modal tracking loop
        }

        keyDownMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self, self.isTracking, event.keyCode == 53 else { // Escape
                return event
            }
            self.cancelTracking()
            return nil
        }
    }

    func detach() {
        stopPolling()
        if let mouseDownMonitor {
            NSEvent.removeMonitor(mouseDownMonitor)
            self.mouseDownMonitor = nil
        }
        if let keyDownMonitor {
            NSEvent.removeMonitor(keyDownMonitor)
            self.keyDownMonitor = nil
        }
        statusButton = nil
    }

    private func beginTracking(button: NSStatusBarButton, statusWindow: NSWindow) {
        stopPolling()

        let buttonScreenRect = statusWindow.convertToScreen(button.convert(button.bounds, to: nil))
        anchorPoint = NSPoint(x: buttonScreenRect.midX, y: buttonScreenRect.minY + 2)
        mouseDownScreenPoint = NSEvent.mouseLocation

        isTracking = true
        didStartDrag = false
        lastSnappedDuration = nil
        latestReading = DragReading(duration: nil, tension: 0)

        button.highlight(true)

        let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.pollMouse()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    private func pollMouse() {
        guard isTracking else {
            stopPolling()
            return
        }

        let current = NSEvent.mouseLocation
        let isLeftButtonDown = (NSEvent.pressedMouseButtons & 1) != 0

        if !isLeftButtonDown {
            finishTracking(releasePoint: current)
            return
        }

        let moveFromPress = hypot(current.x - mouseDownScreenPoint.x, current.y - mouseDownScreenPoint.y)
        let distFromAnchor = hypot(current.x - anchorPoint.x, current.y - anchorPoint.y)

        if !didStartDrag && moveFromPress >= dragActivationThreshold {
            didStartDrag = true
            latestReading = DragDurationMapper.reading(forDistance: Double(distFromAnchor), maxHours: maxHoursProvider())
            lastSnappedDuration = latestReading.duration
            onDragBegan?(anchorPoint, current, latestReading)
            if hapticsEnabledProvider() {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
        } else if didStartDrag {
            latestReading = DragDurationMapper.reading(forDistance: Double(distFromAnchor), maxHours: maxHoursProvider())
            if latestReading.duration != lastSnappedDuration {
                lastSnappedDuration = latestReading.duration
                if hapticsEnabledProvider() {
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                }
            }
            onDragChanged?(anchorPoint, current, latestReading)
        }
    }

    private func finishTracking(releasePoint: NSPoint) {
        let wasDrag = didStartDrag
        let finalReading = latestReading
        stopPolling()

        if wasDrag {
            if !finalReading.isArmed {
                onDragEnded?(nil, releasePoint)
            } else {
                if hapticsEnabledProvider() {
                    NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
                }
                onDragEnded?(finalReading, releasePoint)
            }
        } else {
            onClick?()
        }
    }

    private func cancelTracking() {
        let wasDrag = didStartDrag
        let current = NSEvent.mouseLocation
        stopPolling()
        if wasDrag {
            onDragEnded?(nil, current)
        }
    }

    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
        isTracking = false
        didStartDrag = false
        statusButton?.highlight(false)
    }
}
