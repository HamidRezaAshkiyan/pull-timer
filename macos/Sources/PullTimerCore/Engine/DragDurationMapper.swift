import Foundation

public struct DragReading: Sendable, Equatable {
    /// Snapped duration in seconds, or nil if inside the cancel dead zone.
    public let duration: TimeInterval?
    /// Normalized elastic tension from 0.0 to 1.0.
    public let tension: Double
    /// True when the user has dragged far enough to arm a timer.
    public var isArmed: Bool { duration != nil }

    public init(duration: TimeInterval?, tension: Double) {
        self.duration = duration
        self.tension = tension
    }
}

/// Maps physical drag distance (in points/DIPs) from the menu bar or pull handle
/// to a snapped timer duration using a Gestimer-inspired non-linear elastic curve.
public enum DragDurationMapper {
    public static let deadZonePoints: Double = 22.0
    public static let maxDragPoints: Double = 660.0

    public static func reading(forDistance distance: Double, maxHours: Int = 12) -> DragReading {
        let clampedMaxHours = min(24, max(1, maxHours))
        let maxMinutes = clampedMaxHours * 60

        if distance < deadZonePoints {
            let t = max(0.0, distance / deadZonePoints) * 0.05
            return DragReading(duration: nil, tension: t)
        }

        let tension = min(1.0, max(0.0, (distance - deadZonePoints) / (maxDragPoints - deadZonePoints)))

        let rawMinutes: Int
        if distance < 140.0 {
            // 22..140 pt -> 1..15 min (1-minute steps)
            let progress = (distance - deadZonePoints) / (140.0 - deadZonePoints)
            rawMinutes = 1 + Int(round(progress * 14.0))
        } else if distance < 280.0 {
            // 140..280 pt -> 15..60 min (5-minute steps)
            let progress = (distance - 140.0) / (280.0 - 140.0)
            let steps = Int(round(progress * 9.0)) // 9 * 5 = 45 min
            rawMinutes = 15 + steps * 5
        } else if distance < 460.0 {
            // 280..460 pt -> 60..360 min (15-minute steps, up to 6 hrs)
            let progress = (distance - 280.0) / (460.0 - 280.0)
            let steps = Int(round(progress * 20.0)) // 20 * 15 = 300 min
            rawMinutes = 60 + steps * 15
        } else {
            // 460..660 pt -> 360..maxMinutes (30-minute steps)
            let upperSpan = max(0, maxMinutes - 360)
            if upperSpan == 0 {
                rawMinutes = maxMinutes
            } else {
                let progress = min(1.0, (distance - 460.0) / (maxDragPoints - 460.0))
                let totalSteps = Double(upperSpan) / 30.0
                let steps = Int(round(progress * totalSteps))
                rawMinutes = 360 + steps * 30
            }
        }

        let clampedMinutes = min(maxMinutes, max(1, rawMinutes))
        return DragReading(duration: TimeInterval(clampedMinutes * 60), tension: tension)
    }
}
