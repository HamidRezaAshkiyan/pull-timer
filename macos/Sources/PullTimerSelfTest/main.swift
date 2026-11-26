import Foundation
import PullTimerCore

func assertEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String) {
    if actual != expected {
        fputs("FAIL: \(message) — expected \(expected), got \(actual)\n", stderr)
        exit(1)
    }
}

func assertTrue(_ condition: Bool, _ message: String) {
    if !condition {
        fputs("FAIL: \(message)\n", stderr)
        exit(1)
    }
}

@MainActor
func runAllTests() {
    // 1. Dead zone
    let r0 = DragDurationMapper.reading(forDistance: 0)
    assertTrue(r0.duration == nil && !r0.isArmed, "0pt must be in dead zone")
    let r21 = DragDurationMapper.reading(forDistance: 21.9)
    assertTrue(r21.duration == nil && !r21.isArmed, "21.9pt must be in dead zone")

    // 2. Fine band (1..15 min)
    assertEqual(DragDurationMapper.reading(forDistance: 22.0).duration, 60, "22pt -> 1 min")
    assertEqual(DragDurationMapper.reading(forDistance: 139.9).duration, 15 * 60, "139.9pt -> 15 min")

    // 3. Medium band (5-minute steps)
    let rMid = DragDurationMapper.reading(forDistance: 210.0)
    let midMins = Int((rMid.duration ?? 0) / 60)
    assertEqual(midMins % 5, 0, "Medium band snaps to 5 min")
    assertTrue(midMins >= 15 && midMins <= 60, "Medium band in 15..60 min")

    // 4. Max hours cap
    assertEqual(DragDurationMapper.reading(forDistance: 1000, maxHours: 12).duration, 12 * 3600, "Max 12h cap")
    assertEqual(DragDurationMapper.reading(forDistance: 1000, maxHours: 4).duration, 4 * 3600, "Max 4h cap")

    // 5. Duration formatter
    assertEqual(DurationFormatter.menuBarCountdown(65), "01:05", "Countdown mm:ss")
    assertEqual(DurationFormatter.menuBarCountdown(3661), "1:01:01", "Countdown h:mm:ss")
    assertEqual(DurationFormatter.humanReadable(60), "1 min", "1 min")
    assertEqual(DurationFormatter.humanReadable(3600), "1 hr", "1 hr")
    assertEqual(DurationFormatter.humanReadable(5400), "1 hr 30 min", "1 hr 30 min")
    assertEqual(DurationFormatter.humanReadable(7200), "2 hrs", "2 hrs")

    // 6. TimerStore add / pause / resume / complete / snooze
    let store = TimerStore(storageURL: nil)
    let t0 = Date(timeIntervalSince1970: 1_700_000_000)
    let item = store.addTimer(title: "Brew tea", duration: 180, now: t0)
    assertEqual(store.activeTimers.count, 1, "1 active timer")

    store.togglePause(id: item.id, now: t0.addingTimeInterval(60))
    assertEqual(store.timers.first?.status, .paused, "Paused state")
    store.togglePause(id: item.id, now: t0.addingTimeInterval(300))
    assertEqual(store.timers.first?.status, .running, "Resumed state")

    var firedCount = 0
    store.onTimerCompleted = { _ in firedCount += 1 }
    assertTrue(store.tick(now: t0.addingTimeInterval(419)).isEmpty, "Not yet completed")
    assertEqual(store.tick(now: t0.addingTimeInterval(420)).count, 1, "Completed at t0+420")
    assertEqual(firedCount, 1, "onTimerCompleted fired")
    assertEqual(store.completedTimers.count, 1, "1 completed timer")

    store.snooze(id: item.id, by: 300, now: t0.addingTimeInterval(430))
    assertEqual(store.activeTimers.count, 1, "Snoozed back to active")
    assertEqual(store.activeTimers.first?.snoozeCount, 1, "Snooze count incremented")

    // 7. Persistence round-trip
    let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let fileURL = tempDir.appendingPathComponent("state.json")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let s1 = TimerStore(storageURL: fileURL)
    s1.settings.alertSoundName = "Ping"
    _ = s1.addTimer(title: "Check oven", duration: 900, now: t0)

    let s2 = TimerStore(storageURL: fileURL)
    assertEqual(s2.timers.count, 1, "Persisted timer count")
    assertEqual(s2.timers.first?.title, "Check oven", "Persisted timer title")
    assertEqual(s2.settings.alertSoundName, "Ping", "Persisted sound setting")

    print("PASS: All PullTimerCore self-tests passed!")
}

MainActor.assumeIsolated {
    runAllTests()
}
