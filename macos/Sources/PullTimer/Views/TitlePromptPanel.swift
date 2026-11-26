import AppKit
import PullTimerCore
import SwiftUI

/// Compact floating panel shown right where the user releases the elastic drag,
/// allowing them to quickly type a single- or multi-line title (Option+Return for newline).
@MainActor
final class TitlePromptPanelController {
    private var panel: KeyableFloatingPanel?

    func show(
        near screenPoint: NSPoint,
        initialDuration: TimeInterval,
        onConfirm: @escaping (String, TimeInterval) -> Void,
        onCancel: @escaping () -> Void
    ) {
        dismiss()

        let panelSize = NSSize(width: 310, height: 176)
        let screenFrame = (NSScreen.screens.first(where: { NSMouseInRect(screenPoint, $0.frame, false) }) ?? NSScreen.main)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        var originX = screenPoint.x - panelSize.width * 0.5
        var originY = screenPoint.y - panelSize.height * 0.5
        originX = max(screenFrame.minX + 12, min(screenFrame.maxX - panelSize.width - 12, originX))
        originY = max(screenFrame.minY + 12, min(screenFrame.maxY - panelSize.height - 12, originY))

        let hosting = NSHostingController(
            rootView: TitlePromptView(
                initialDuration: initialDuration,
                onConfirm: { [weak self] title, duration in
                    self?.dismiss()
                    onConfirm(title, duration)
                },
                onCancel: { [weak self] in
                    self?.dismiss()
                    onCancel()
                }
            )
        )

        let floating = KeyableFloatingPanel(
            contentRect: NSRect(origin: NSPoint(x: originX, y: originY), size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        floating.level = .floating
        floating.backgroundColor = .clear
        floating.isOpaque = false
        floating.hasShadow = true
        floating.isMovableByWindowBackground = true
        floating.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        floating.contentViewController = hosting

        NSApp.activate(ignoringOtherApps: true)
        floating.makeKeyAndOrderFront(nil)
        self.panel = floating
    }

    func dismiss() {
        panel?.orderOut(nil)
        panel = nil
    }
}

private final class KeyableFloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
private final class TitlePromptModel: ObservableObject {
    @Published var title: String = ""
    @Published var duration: TimeInterval

    init(duration: TimeInterval) {
        self.duration = duration
    }
}

private struct TitlePromptView: View {
    @ObservedObject private var model: TitlePromptModel
    let onConfirm: (String, TimeInterval) -> Void
    let onCancel: () -> Void

    init(
        initialDuration: TimeInterval,
        onConfirm: @escaping (String, TimeInterval) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.model = TitlePromptModel(duration: initialDuration)
        self.onConfirm = onConfirm
        self.onCancel = onCancel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label(DurationFormatter.humanReadable(model.duration), systemImage: "timer")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Spacer()

                Text("at \(DurationFormatter.targetClockTime(for: model.duration))")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            MultilineTitleEditor(
                text: $model.title,
                placeholder: "What's this timer for?",
                onCommit: { onConfirm(model.title, model.duration) },
                onCancel: onCancel
            )
            .frame(height: 54)
            .padding(6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.accentColor.opacity(0.45), lineWidth: 1)
            )

            HStack(spacing: 6) {
                quickAdjustButton("-1m", delta: -60)
                quickAdjustButton("+1m", delta: 60)
                quickAdjustButton("+5m", delta: 300)

                Spacer()

                Button("Cancel") {
                    onCancel()
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)

                Button("Start") {
                    onConfirm(model.title, model.duration)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            Text("Return to start • Option+Return for newline • Esc to cancel")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .frame(width: 310)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }

    private func quickAdjustButton(_ label: String, delta: TimeInterval) -> some View {
        Button(label) {
            model.duration = max(60, model.duration + delta)
        }
        .buttonStyle(.bordered)
        .controlSize(.mini)
    }
}

/// NSTextView wrapper supporting Return = submit, Option+Return = newline, Esc = cancel,
/// and automatic focus on appear.
private struct MultilineTitleEditor: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let onCommit: () -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = false
        scrollView.drawsBackground = false

        let textView = SubmitAwareTextView()
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.drawsBackground = false
        textView.font = NSFont.systemFont(ofSize: 13)
        textView.textColor = .labelColor
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        textView.placeholderText = placeholder
        textView.onCommit = onCommit
        textView.onCancel = onCancel

        scrollView.documentView = textView

        DispatchQueue.main.async {
            textView.window?.makeFirstResponder(textView)
        }
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        if let textView = nsView.documentView as? SubmitAwareTextView, textView.string != text {
            textView.string = text
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MultilineTitleEditor
        init(_ parent: MultilineTitleEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            if let tv = notification.object as? NSTextView {
                parent.text = tv.string
            }
        }
    }
}

private final class SubmitAwareTextView: NSTextView {
    var placeholderText: String = ""
    var onCommit: (() -> Void)?
    var onCancel: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            onCancel?()
            return
        }
        if event.keyCode == 36 || event.keyCode == 76 { // Return / Enter
            if event.modifierFlags.contains(.option) {
                insertNewline(nil)
            } else {
                onCommit?()
            }
            return
        }
        super.keyDown(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if string.isEmpty, !placeholderText.isEmpty {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font ?? NSFont.systemFont(ofSize: 13),
                .foregroundColor: NSColor.placeholderTextColor
            ]
            (placeholderText as NSString).draw(at: NSPoint(x: 5, y: 0), withAttributes: attrs)
        }
    }
}
