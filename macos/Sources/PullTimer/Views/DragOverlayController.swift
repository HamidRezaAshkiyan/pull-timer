import AppKit
import PullTimerCore

/// Full-screen, transparent, click-through overlay that renders the elastic rubber band
/// from the menu bar anchor point to the cursor, plus a live duration & target-time badge.
@MainActor
final class DragOverlayController {
    private var panel: FullScreenOverlayPanel?
    private var canvasView: ElasticDragCanvasView?

    func begin(anchorScreenPoint: NSPoint, currentScreenPoint: NSPoint, reading: DragReading) {
        let screen = NSScreen.screens.first(where: { NSMouseInRect(anchorScreenPoint, $0.frame, false) }) ?? NSScreen.main
        guard let screen else { return }

        let canvas = ElasticDragCanvasView(frame: NSRect(origin: .zero, size: screen.frame.size))
        canvas.screenOrigin = screen.frame.origin
        canvas.update(anchor: anchorScreenPoint, cursor: currentScreenPoint, reading: reading)

        let overlay = FullScreenOverlayPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        overlay.level = .screenSaver
        overlay.backgroundColor = .clear
        overlay.isOpaque = false
        overlay.hasShadow = false
        overlay.ignoresMouseEvents = true
        overlay.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        overlay.contentView = canvas
        overlay.setFrame(screen.frame, display: true)
        overlay.orderFrontRegardless()
        canvas.displayIfNeeded()

        self.panel = overlay
        self.canvasView = canvas
    }

    func update(anchorScreenPoint: NSPoint, currentScreenPoint: NSPoint, reading: DragReading) {
        canvasView?.update(anchor: anchorScreenPoint, cursor: currentScreenPoint, reading: reading)
        canvasView?.displayIfNeeded()
        panel?.displayIfNeeded()
    }

    func end() {
        panel?.orderOut(nil)
        panel = nil
        canvasView = nil
    }
}

private final class FullScreenOverlayPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

private final class ElasticDragCanvasView: NSView {
    var screenOrigin: NSPoint = .zero
    private var anchor: NSPoint = .zero
    private var cursor: NSPoint = .zero
    private var reading = DragReading(duration: nil, tension: 0)

    override var isOpaque: Bool { false }

    func update(anchor: NSPoint, cursor: NSPoint, reading: DragReading) {
        self.anchor = NSPoint(x: anchor.x - screenOrigin.x, y: anchor.y - screenOrigin.y)
        self.cursor = NSPoint(x: cursor.x - screenOrigin.x, y: cursor.y - screenOrigin.y)
        self.reading = reading
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        let accentColor = colorForTension(reading.tension, armed: reading.isArmed)

        // 1. Draw elastic cord (quadratic Bezier with subtle gravity/elastic sag)
        let dx = cursor.x - anchor.x
        let dy = cursor.y - anchor.y
        let dist = hypot(dx, dy)
        let sag = min(28.0, dist * 0.08) * (1.0 - reading.tension * 0.65)
        let controlPoint = NSPoint(
            x: (anchor.x + cursor.x) * 0.5,
            y: (anchor.y + cursor.y) * 0.5 - sag
        )

        let cordPath = CGMutablePath()
        cordPath.move(to: anchor)
        cordPath.addQuadCurve(to: cursor, control: controlPoint)

        // Soft outer glow
        ctx.saveGState()
        ctx.addPath(cordPath)
        ctx.setStrokeColor(accentColor.withAlphaComponent(0.28).cgColor)
        ctx.setLineWidth(max(4.0, 9.0 - reading.tension * 3.0))
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()

        // Crisp elastic core
        ctx.saveGState()
        ctx.addPath(cordPath)
        ctx.setStrokeColor(accentColor.cgColor)
        ctx.setLineWidth(max(2.0, 4.5 - reading.tension * 1.8))
        ctx.setLineCap(.round)
        if !reading.isArmed {
            ctx.setLineDash(phase: 0, lengths: [5, 5])
        }
        ctx.strokePath()
        ctx.restoreGState()

        // 2. Anchor pin dot at menu bar
        let anchorRadius: CGFloat = 5.0
        ctx.setFillColor(accentColor.cgColor)
        ctx.fillEllipse(in: CGRect(
            x: anchor.x - anchorRadius,
            y: anchor.y - anchorRadius,
            width: anchorRadius * 2,
            height: anchorRadius * 2
        ))

        // 3. Cursor knot dot
        let knotRadius: CGFloat = 6.0
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(
            x: cursor.x - knotRadius,
            y: cursor.y - knotRadius,
            width: knotRadius * 2,
            height: knotRadius * 2
        ))
        ctx.setStrokeColor(accentColor.cgColor)
        ctx.setLineWidth(2.5)
        ctx.strokeEllipse(in: CGRect(
            x: cursor.x - knotRadius,
            y: cursor.y - knotRadius,
            width: knotRadius * 2,
            height: knotRadius * 2
        ))

        // 4. Floating glassmorphic duration pill next to cursor
        drawBadge(in: ctx, accentColor: accentColor)
    }

    private func drawBadge(in ctx: CGContext, accentColor: NSColor) {
        let primaryText: String
        let secondaryText: String
        if let duration = reading.duration {
            primaryText = DurationFormatter.humanReadable(duration)
            secondaryText = "at \(DurationFormatter.targetClockTime(for: duration))"
        } else {
            primaryText = "Release to cancel"
            secondaryText = "Pull down further to set"
        }

        let primaryAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 16, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let secondaryAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium),
            .foregroundColor: NSColor.white.withAlphaComponent(0.75)
        ]

        let primarySize = (primaryText as NSString).size(withAttributes: primaryAttrs)
        let secondarySize = (secondaryText as NSString).size(withAttributes: secondaryAttrs)

        let dialSize: CGFloat = 30
        let padH: CGFloat = 14
        let padV: CGFloat = 10
        let gap: CGFloat = 10
        let textWidth = max(primarySize.width, secondarySize.width)
        let pillWidth = padH + dialSize + gap + textWidth + padH
        let pillHeight = max(dialSize, primarySize.height + secondarySize.height + 2) + padV * 2

        // Position pill slightly below-right of cursor, clamped inside screen
        var pillX = cursor.x + 18
        var pillY = cursor.y - pillHeight * 0.5
        if pillX + pillWidth > bounds.width - 12 {
            pillX = cursor.x - pillWidth - 18
        }
        pillX = max(12, min(bounds.width - pillWidth - 12, pillX))
        pillY = max(12, min(bounds.height - pillHeight - 36, pillY))

        let pillRect = CGRect(x: pillX, y: pillY, width: pillWidth, height: pillHeight)
        let pillPath = CGPath(roundedRect: pillRect, cornerWidth: 14, cornerHeight: 14, transform: nil)

        // Pill background with shadow
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 16, color: NSColor.black.withAlphaComponent(0.38).cgColor)
        ctx.addPath(pillPath)
        ctx.setFillColor(NSColor(calibratedWhite: 0.11, alpha: 0.92).cgColor)
        ctx.fillPath()
        ctx.restoreGState()

        // Pill border
        ctx.saveGState()
        ctx.addPath(pillPath)
        ctx.setStrokeColor(accentColor.withAlphaComponent(0.65).cgColor)
        ctx.setLineWidth(1.25)
        ctx.strokePath()
        ctx.restoreGState()

        // Mini radial dial inside pill
        let dialCenter = CGPoint(x: pillRect.minX + padH + dialSize * 0.5, y: pillRect.midY)
        let dialRadius = dialSize * 0.44

        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.18).cgColor)
        ctx.setLineWidth(3.0)
        ctx.strokeEllipse(in: CGRect(
            x: dialCenter.x - dialRadius,
            y: dialCenter.y - dialRadius,
            width: dialRadius * 2,
            height: dialRadius * 2
        ))

        if reading.isArmed {
            let sweep = max(0.08, reading.tension) * .pi * 2.0
            let startAngle: CGFloat = .pi / 2.0
            let endAngle = startAngle - sweep
            ctx.saveGState()
            ctx.setStrokeColor(accentColor.cgColor)
            ctx.setLineWidth(3.2)
            ctx.setLineCap(.round)
            ctx.addArc(center: dialCenter, radius: dialRadius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Draw primary & secondary text
        let textX = pillRect.minX + padH + dialSize + gap
        let totalTextHeight = primarySize.height + secondarySize.height + 2
        let textBaseY = pillRect.midY - totalTextHeight * 0.5

        (secondaryText as NSString).draw(
            at: NSPoint(x: textX, y: textBaseY),
            withAttributes: secondaryAttrs
        )
        (primaryText as NSString).draw(
            at: NSPoint(x: textX, y: textBaseY + secondarySize.height + 2),
            withAttributes: primaryAttrs
        )
    }

    private func colorForTension(_ t: Double, armed: Bool) -> NSColor {
        if !armed {
            return NSColor.systemGray
        }
        if t < 0.35 {
            return NSColor(calibratedRed: 0.22, green: 0.78, blue: 0.85, alpha: 1.0) // Teal/Cyan
        } else if t < 0.7 {
            return NSColor(calibratedRed: 0.98, green: 0.70, blue: 0.20, alpha: 1.0) // Warm Amber
        } else {
            return NSColor(calibratedRed: 0.96, green: 0.38, blue: 0.32, alpha: 1.0) // Vibrant Coral
        }
    }
}
