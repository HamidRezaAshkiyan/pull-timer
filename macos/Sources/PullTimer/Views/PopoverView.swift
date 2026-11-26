import Combine
import PullTimerCore
import SwiftUI

@MainActor
private final class PopoverViewModel: ObservableObject {
    @Published var showSettings = false
    @Published var now = Date()
}

struct PopoverView: View {
    @ObservedObject var store: TimerStore
    let onQuickCreate: (TimeInterval) -> Void
    let onPreviewSound: (String) -> Void
    let onLaunchAtLoginChanged: (Bool) -> Void
    let onHotKeyToggled: (Bool) -> Void
    let onQuit: () -> Void

    @ObservedObject private var viewModel = PopoverViewModel()

    private let uiTicker = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
    private let presets: [(String, TimeInterval)] = [
        ("1m", 60),
        ("5m", 300),
        ("10m", 600),
        ("15m", 900),
        ("30m", 1800),
        ("1h", 3600)
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            if viewModel.showSettings {
                SettingsView(
                    settings: $store.settings,
                    onPreviewSound: onPreviewSound,
                    onLaunchAtLoginChanged: onLaunchAtLoginChanged,
                    onHotKeyToggled: onHotKeyToggled
                )
            } else {
                timersContent
            }

            Divider()
            footer
        }
        .frame(width: 340)
        .onReceive(uiTicker) { tick in
            viewModel.now = tick
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "timer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.tint)
                Text("PullTimer")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
            }

            Spacer()

            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    viewModel.showSettings.toggle()
                }
            } label: {
                Image(systemName: viewModel.showSettings ? "list.bullet" : "gearshape")
                    .font(.system(size: 13))
            }
            .buttonStyle(.borderless)
            .help(viewModel.showSettings ? "Timers" : "Settings")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var timersContent: some View {
        VStack(spacing: 0) {
            // Quick drag tip + instant presets
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(.teal)
                    Text("Pull down from the menu bar icon to set a timer")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 6) {
                    ForEach(presets, id: \.0) { label, seconds in
                        Button(label) {
                            onQuickCreate(seconds)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.03))

            Divider()

            if store.activeTimers.isEmpty && store.completedTimers.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 24))
                        .foregroundStyle(.tertiary)
                    Text("No active timers")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("Drag the menu bar icon downward or press ⌘⇧G")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        if !store.activeTimers.isEmpty {
                            ForEach(store.activeTimers) { item in
                                ActiveTimerRow(
                                    item: item,
                                    now: viewModel.now,
                                    onTogglePause: { store.togglePause(id: item.id) },
                                    onSnooze: { store.snooze(id: item.id, by: 300) },
                                    onDelete: { store.delete(id: item.id) }
                                )
                            }
                        }

                        if !store.completedTimers.isEmpty {
                            HStack {
                                Text("Completed")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Clear") {
                                    store.clearCompleted()
                                }
                                .buttonStyle(.plain)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            .padding(.top, 6)

                            ForEach(store.completedTimers) { item in
                                CompletedTimerRow(
                                    item: item,
                                    onRestart: { store.restart(id: item.id) },
                                    onDelete: { store.delete(id: item.id) }
                                )
                            }
                        }
                    }
                    .padding(12)
                }
                .frame(maxHeight: 280)
            }
        }
    }

    private var footer: some View {
        HStack {
            Text("⌘⇧G Quick Timer")
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Spacer()
            Button("Quit") {
                onQuit()
            }
            .buttonStyle(.plain)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

private struct ActiveTimerRow: View {
    let item: PullTimerItem
    let now: Date
    let onTogglePause: () -> Void
    let onSnooze: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(3)
                    Text(item.status == .paused ? "Paused" : "Ends at \(DurationFormatter.targetClockTime(for: item.remaining(at: now), from: now))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(DurationFormatter.menuBarCountdown(item.remaining(at: now)))
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundStyle(item.status == .paused ? .secondary : .primary)
            }

            ProgressView(value: item.progress(at: now))
                .progressViewStyle(.linear)
                .tint(item.status == .paused ? .gray : .teal)

            HStack(spacing: 8) {
                Button {
                    onTogglePause()
                } label: {
                    Label(item.status == .paused ? "Resume" : "Pause", systemImage: item.status == .paused ? "play.fill" : "pause.fill")
                        .font(.caption2)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Button("+5m") {
                    onSnooze()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Spacer()

                Button {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                        .font(.caption2)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }
}

private struct CompletedTimerRow: View {
    let item: PullTimerItem
    let onRestart: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.caption)

            Text(item.displayTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer()

            Button {
                onRestart()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.caption2)
            }
            .buttonStyle(.borderless)
            .help("Restart timer")

            Button {
                onDelete()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.03))
        )
    }
}
