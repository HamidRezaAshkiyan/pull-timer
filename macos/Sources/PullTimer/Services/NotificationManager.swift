import AppKit
import Foundation
import PullTimerCore
import UserNotifications

@MainActor
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    var onSnoozeRequested: ((UUID, TimeInterval) -> Void)?

    override init() {
        super.init()
        if isBundledApp {
            let center = UNUserNotificationCenter.current()
            center.delegate = self
            registerCategories(center)
        }
    }

    func requestAuthorizationIfNeeded() {
        guard isBundledApp else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    private func registerCategories(_ center: UNUserNotificationCenter) {
        let snooze5 = UNNotificationAction(
            identifier: "SNOOZE_5",
            title: "Snooze 5 min",
            options: []
        )
        let dismiss = UNNotificationAction(
            identifier: "DISMISS",
            title: "Dismiss",
            options: [.destructive]
        )
        let category = UNNotificationCategory(
            identifier: "PULLTIMER_DONE",
            actions: [snooze5, dismiss],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }

    func playSound(named soundName: String) {
        if let sound = NSSound(named: NSSound.Name(soundName)) {
            sound.play()
        } else {
            NSSound.beep()
        }
    }

    func notifyTimerCompleted(_ item: PullTimerItem, settings: PullTimerSettings) {
        if settings.soundEnabled {
            playSound(named: settings.alertSoundName)
        }

        if settings.hapticFeedbackEnabled {
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        }

        guard isBundledApp else { return }

        let content = UNMutableNotificationContent()
        content.title = "PullTimer — Time's Up"
        content.body = item.displayTitle
        content.categoryIdentifier = "PULLTIMER_DONE"
        content.userInfo = ["timerID": item.id.uuidString]
        content.interruptionLevel = .timeSensitive

        let request = UNNotificationRequest(
            identifier: "pulltimer-\(item.id.uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == "SNOOZE_5",
           let idStr = response.notification.request.content.userInfo["timerID"] as? String,
           let uuid = UUID(uuidString: idStr) {
            Task { @MainActor in
                self.onSnoozeRequested?(uuid, 300)
            }
        }
        completionHandler()
    }
}
