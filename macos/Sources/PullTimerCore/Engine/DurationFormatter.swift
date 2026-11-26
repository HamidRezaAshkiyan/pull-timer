import Foundation

public enum DurationFormatter {
    /// Compact menu bar / tray countdown format: "04:59", "1:25:00", or "12s".
    public static func menuBarCountdown(_ seconds: TimeInterval) -> String {
        let totalSeconds = max(0, Int(ceil(seconds)))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let secs = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        } else {
            return String(format: "%02d:%02d", minutes, secs)
        }
    }

    /// Human-readable drag badge format: "1 min", "15 min", "1 hr", "1 hr 30 min".
    public static func humanReadable(_ seconds: TimeInterval) -> String {
        let totalMinutes = max(1, Int(round(seconds / 60.0)))
        if seconds < 60 {
            let secs = max(1, Int(round(seconds)))
            return "\(secs) sec"
        }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 {
            return "\(minutes) min"
        } else if minutes == 0 {
            return hours == 1 ? "1 hr" : "\(hours) hrs"
        } else {
            let hrLabel = hours == 1 ? "1 hr" : "\(hours) hrs"
            return "\(hrLabel) \(minutes) min"
        }
    }

    /// Target fire clock time: "5:42 PM" (or 24h based on locale).
    public static func targetClockTime(for duration: TimeInterval, from now: Date = Date()) -> String {
        let target = now.addingTimeInterval(duration)
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: target)
    }
}
