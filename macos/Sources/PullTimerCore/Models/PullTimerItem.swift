import Foundation

public enum TimerStatus: String, Codable, Sendable, Equatable {
    case running
    case paused
    case completed
}

public struct PullTimerItem: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public var title: String
    public var totalDuration: TimeInterval
    public var createdAt: Date
    public var fireDate: Date
    public var pausedRemaining: TimeInterval?
    public var status: TimerStatus
    public var completedAt: Date?
    public var snoozeCount: Int

    public init(
        id: UUID = UUID(),
        title: String,
        totalDuration: TimeInterval,
        createdAt: Date = Date(),
        fireDate: Date? = nil,
        pausedRemaining: TimeInterval? = nil,
        status: TimerStatus = .running,
        completedAt: Date? = nil,
        snoozeCount: Int = 0
    ) {
        self.id = id
        self.title = title
        self.totalDuration = max(1, totalDuration)
        self.createdAt = createdAt
        self.fireDate = fireDate ?? createdAt.addingTimeInterval(max(1, totalDuration))
        self.pausedRemaining = pausedRemaining
        self.status = status
        self.completedAt = completedAt
        self.snoozeCount = snoozeCount
    }

    public func remaining(at now: Date = Date()) -> TimeInterval {
        switch status {
        case .running:
            return max(0, fireDate.timeIntervalSince(now))
        case .paused:
            return max(0, pausedRemaining ?? 0)
        case .completed:
            return 0
        }
    }

    public func progress(at now: Date = Date()) -> Double {
        guard totalDuration > 0 else { return 1.0 }
        let rem = remaining(at: now)
        return min(1.0, max(0.0, 1.0 - (rem / totalDuration)))
    }

    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "\(DurationFormatter.humanReadable(totalDuration)) Timer"
        }
        return trimmed
    }
}
