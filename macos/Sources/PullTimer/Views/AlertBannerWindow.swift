import AppKit
import PullTimerCore
import SwiftUI

/// Persistent always-on-top alert banner so completed timers stay visible until acknowledged.
@MainActor
final class AlertBannerController {
    private var panels: [UUID: NSPanel] = [:]

    func showAlert(
        for item: PullTimerItem,
        onSnooze: @escaping (UUID, TimeInterval) -> Void,
        onDismiss: @escaping (UUID) -> Void
    ) {
        dismiss(id: item.id)

        let screen = NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        let width: CGFloat = 330
        let height: CGFloat = 114
        let stackOffset = CGFloat(panels.count) * (height + 10)
        let origin = NSPoint(
            x: visible.maxX - width - 16,
            y: visible.maxY - height - 16 - stackOffset
        )

        let hosting = NSHostingController(
            rootView: AlertBannerView(
                item: item,
                onSnooze: { [weak self] seconds in
                    self?.dismiss(id: item.id)
                    onSnooze(item.id, seconds)
                },
                onDismiss: { [weak self] in
                    self?.dismiss(id: item.id)
                    onDismiss(item.id)
                }
            )
        )

        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: NSSize(width: width, height: height)),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentViewController = hosting
        panel.orderFrontRegardless()

        panels[item.id] = panel
    }

    func dismiss(id: UUID) {
        panels[id]?.orderOut(nil)
        panels.removeValue(forKey: id)
    }
}

private struct AlertBannerView: View {
    let item: PullTimerItem
    let onSnooze: (TimeInterval) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "bell.and.waves.left.and.right.fill")
                    .foregroundStyle(.orange)
                    .font(.system(size: 16))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Time's Up")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                    Text(item.displayTitle)
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(2)
                }

                Spacer()
            }

            HStack(spacing: 8) {
                Button("+5m") { onSnooze(300) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                Button("+10m") { onSnooze(600) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                Spacer()

                Button("Dismiss") { onDismiss() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 330)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.orange.opacity(0.55), lineWidth: 1.5)
        )
    }
}
