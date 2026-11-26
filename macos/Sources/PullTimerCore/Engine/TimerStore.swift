import Foundation

public struct TimerStoreSnapshot: Codable, Sendable, Equatable {
    public var timers: [PullTimerItem]
    public var settings: PullTimerSettings

    public init(timers: [PullTimerItem] = [], settings: PullTimerSettings = PullTimerSettings()) {
        self.timers = timers
        self.settings = settings
    }
}

/// Manages multiple concurrent timers, countdown ticks, snoozing, and JSON persistence.
@MainActor
public final class TimerStore: ObservableObject {
    @Published public private(set) var timers: [PullTimerItem] = []
    @Published public var settings: PullTimerSettings {
        didSet { save() }
    }

    /// Invoked whenever one or more timers transition from `.running` to `.completed`.
    public var onTimerCompleted: ((PullTimerItem) -> Void)?

    private let storageURL: URL?

    public init(storageURL: URL? = TimerStore.defaultStorageURL()) {
        self.storageURL = storageURL
        self.settings = PullTimerSettings()
        load()
    }

    public static func defaultStorageURL() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return appSupport
            .appendingPathComponent("PullTimer", isDirectory: true)
            .appendingPathComponent("state.json")
    }

    public var activeTimers: [PullTimerItem] {
        timers
            .filter { $0.status != .completed }
            .sorted { lhs, rhs in
                if lhs.status != rhs.status {
                    return lhs.status == .running
                }
                return lhs.remaining() < rhs.remaining()
            }
    }

    public var completedTimers: [PullTimerItem] {
        timers
            .filter { $0.status == .completed }
            .sorted { ($0.completedAt ?? $0.fireDate) > ($1.completedAt ?? $1.fireDate) }
    }

    /// The running timer closest to expiring (used for live menu bar / tray countdown).
    public func nextExpiringTimer(at now: Date = Date()) -> PullTimerItem? {
        timers
            .filter { $0.status == .running }
            .min { $0.remaining(at: now) < $1.remaining(at: now) }
    }

    @discardableResult
    public func addTimer(title: String, duration: TimeInterval, now: Date = Date()) -> PullTimerItem {
        let clamped = max(1, duration)
        let item = PullTimerItem(
            title: title,
            totalDuration: clamped,
            createdAt: now,
            fireDate: now.addingTimeInterval(clamped),
            status: .running
        )
        timers.append(item)
        save()
        return item
    }

    public func updateTitle(id: UUID, title: String) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        timers[idx].title = title
        save()
    }

    public func togglePause(id: UUID, now: Date = Date()) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        switch timers[idx].status {
        case .running:
            let rem = timers[idx].remaining(at: now)
            timers[idx].pausedRemaining = max(1, rem)
            timers[idx].status = .paused
        case .paused:
            let rem = max(1, timers[idx].pausedRemaining ?? timers[idx].totalDuration)
            timers[idx].fireDate = now.addingTimeInterval(rem)
            timers[idx].pausedRemaining = nil
            timers[idx].status = .running
        case .completed:
            return
        }
        save()
    }

    public func snooze(id: UUID, by extraDuration: TimeInterval = 300, now: Date = Date()) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        let added = max(1, extraDuration)
        switch timers[idx].status {
        case .running:
            let currentRemaining = timers[idx].remaining(at: now)
            let newRemaining = currentRemaining + added
            timers[idx].fireDate = now.addingTimeInterval(newRemaining)
            timers[idx].totalDuration = max(timers[idx].totalDuration, newRemaining)
        case .paused:
            let currentRemaining = timers[idx].pausedRemaining ?? 0
            let newRemaining = currentRemaining + added
            timers[idx].pausedRemaining = newRemaining
            timers[idx].totalDuration = max(timers[idx].totalDuration, newRemaining)
        case .completed:
            timers[idx].totalDuration = added
            timers[idx].fireDate = now.addingTimeInterval(added)
            timers[idx].pausedRemaining = nil
            timers[idx].completedAt = nil
            timers[idx].status = .running
        }
        timers[idx].snoozeCount += 1
        save()
    }

    public func restart(id: UUID, now: Date = Date()) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        let dur = max(1, timers[idx].totalDuration)
        timers[idx].fireDate = now.addingTimeInterval(dur)
        timers[idx].pausedRemaining = nil
        timers[idx].completedAt = nil
        timers[idx].status = .running
        save()
    }

    public func delete(id: UUID) {
        timers.removeAll { $0.id == id }
        save()
    }

    public func clearCompleted() {
        timers.removeAll { $0.status == .completed }
        save()
    }

    /// Evaluates running timers against `now` and returns any that just completed.
    @discardableResult
    public func tick(now: Date = Date()) -> [PullTimerItem] {
        var newlyCompleted: [PullTimerItem] = []
        var changed = false

        for idx in timers.indices {
            if timers[idx].status == .running && timers[idx].fireDate <= now {
                timers[idx].status = .completed
                timers[idx].completedAt = now
                timers[idx].pausedRemaining = nil
                newlyCompleted.append(timers[idx])
                changed = true
            }
        }

        if changed {
            save()
            for item in newlyCompleted {
                onTimerCompleted?(item)
            }
        }

        return newlyCompleted
    }

    public func save() {
        guard let url = storageURL else { return }
        do {
            let dir = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let snapshot = TimerStoreSnapshot(timers: timers, settings: settings)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshot)
            try data.write(to: url, options: .atomic)
        } catch {
            // Best-effort persistence
        }
    }

    private func load() {
        guard let url = storageURL,
              let data = try? Data(contentsOf: url) else {
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let snapshot = try? decoder.decode(TimerStoreSnapshot.self, from: data) {
            self.timers = snapshot.timers
            self.settings = snapshot.settings
        }
    }
}
