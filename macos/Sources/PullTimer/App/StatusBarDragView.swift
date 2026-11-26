import AppKit
import PullTimerCore

/// Transparent overlay view installed on `NSStatusItem.button` to distinguish a normal click
/// from Gestimer's signature elastic pull-down drag across the entire screen.
@MainActor
final class StatusBarDragView: NSView {
    var maxHoursProvider: () -> Int = { 12 }
    var hapticsEnabledProvider: () -> Bool = { true }

    var onClick: (() -> Void)?
    var onDragBegan: ((NSPoint, NSPoint, DragReading) -> Void)?
    var onDragChanged: ((NSPoint, NSPoint, DragReading) -> Void)?
    var onDragEnded: ((DragReading?, NSPoint) -> Void)?

    private let dragActivationThreshold: CGFloat = 18.0

    override func mouseDown(with event: NSEvent) {
        guard let window else {
            onClick?()
            return
        }

        let buttonScreenRect = window.convertToScreen(convert(bounds, to: nil))
        let anchorPoint = NSPoint(x: buttonScreenRect.midX, y: buttonScreenRect.minY + 4)

        var didStartDrag = false
        var lastSnappedDuration: TimeInterval?
        var latestReading = DragReading(duration: nil, tension: 0)
        var latestMouse = NSEvent.mouseLocation
        var cancelledByEscape = false

        window.trackEvents(
            matching: [.leftMouseDragged, .leftMouseUp, .keyDown],
            timeout: NSEvent.foreverDuration,
            mode: .eventTracking
        ) { trackedEvent, stop in
            guard let trackedEvent else { return }

            switch trackedEvent.type {
            case .keyDown:
                if trackedEvent.keyCode == 53 { // Escape
                    cancelledByEscape = true
                    stop.pointee = true
                }

            case .leftMouseDragged:
                let current = NSEvent.mouseLocation
                latestMouse = current
                let dx = current.x - anchorPoint.x
                let dy = current.y - anchorPoint.y
                let dist = hypot(dx, dy)

                if !didStartDrag && dist >= dragActivationThreshold {
                    didStartDrag = true
                    latestReading = DragDurationMapper.reading(forDistance: Double(dist), maxHours: maxHoursProvider())
                    lastSnappedDuration = latestReading.duration
                    onDragBegan?(anchorPoint, current, latestReading)
                    if hapticsEnabledProvider() {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    }
                } else if didStartDrag {
                    latestReading = DragDurationMapper.reading(forDistance: Double(dist), maxHours: maxHoursProvider())
                    if latestReading.duration != lastSnappedDuration {
                        lastSnappedDuration = latestReading.duration
                        if hapticsEnabledProvider() {
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        }
                    }
                    onDragChanged?(anchorPoint, current, latestReading)
                }

            case .leftMouseUp:
                latestMouse = NSEvent.mouseLocation
                stop.pointee = true

            default:
                break
            }
        }

        if didStartDrag {
            if cancelledByEscape || !latestReading.isArmed {
                onDragEnded?(nil, latestMouse)
            } else {
                if hapticsEnabledProvider() {
                    NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
                }
                onDragEnded?(latestReading, latestMouse)
            }
        } else if !cancelledByEscape {
            onClick?()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        onClick?()
    }
}
