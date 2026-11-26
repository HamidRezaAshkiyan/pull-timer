import Foundation

public struct PullTimerSettings: Codable, Sendable, Equatable {
    public var showMenuBarCountdown: Bool
    public var hapticFeedbackEnabled: Bool
    public var soundEnabled: Bool
    public var alertSoundName: String
    public var persistentAlertBanner: Bool
    public var launchAtLogin: Bool
    public var maxDragHours: Int
    public var globalShortcutEnabled: Bool

    public static let availableSounds: [String] = [
        "Glass",
        "Ping",
        "Pop",
        "Purr",
        "Submarine",
        "Hero",
        "Funk",
        "Blow",
        "Tink"
    ]

    public init(
        showMenuBarCountdown: Bool = true,
        hapticFeedbackEnabled: Bool = true,
        soundEnabled: Bool = true,
        alertSoundName: String = "Glass",
        persistentAlertBanner: Bool = true,
        launchAtLogin: Bool = false,
        maxDragHours: Int = 12,
        globalShortcutEnabled: Bool = true
    ) {
        self.showMenuBarCountdown = showMenuBarCountdown
        self.hapticFeedbackEnabled = hapticFeedbackEnabled
        self.soundEnabled = soundEnabled
        self.alertSoundName = alertSoundName
        self.persistentAlertBanner = persistentAlertBanner
        self.launchAtLogin = launchAtLogin
        self.maxDragHours = min(24, max(1, maxDragHours))
        self.globalShortcutEnabled = globalShortcutEnabled
    }
}
