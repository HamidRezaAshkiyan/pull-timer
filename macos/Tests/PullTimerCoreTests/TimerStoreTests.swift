import XCTest
@testable import PullTimerCore

@MainActor
final class TimerStoreTests: XCTestCase {
    func testAddPauseResumeAndComplete() {
        let store = TimerStore(storageURL: nil)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        let item = store.addTimer(title: "Brew tea", duration: 180, now: t0)
        XCTAssertEqual(store.activeTimers.count, 1)
        XCTAssertEqual(item.remaining(at: t0.addingTimeInterval(60)), 120, accuracy: 0.01)

        // Pause at t0 + 60s
        store.togglePause(id: item.id, now: t0.addingTimeInterval(60))
        XCTAssertEqual(store.timers.first?.status, .paused)
        XCTAssertEqual(store.timers.first?.remaining(at: t0.addingTimeInterval(1000)) ?? 0, 120, accuracy: 0.01)

        // Resume at t0 + 300s -> should fire at t0 + 420s
        store.togglePause(id: item.id, now: t0.addingTimeInterval(300))
        XCTAssertEqual(store.timers.first?.status, .running)

        var fired: [PullTimerItem] = []
        store.onTimerCompleted = { fired.append($0) }

        let before = store.tick(now: t0.addingTimeInterval(419))
        XCTAssertTrue(before.isEmpty)

        let after = store.tick(now: t0.addingTimeInterval(420))
        XCTAssertEqual(after.count, 1)
        XCTAssertEqual(fired.count, 1)
        XCTAssertEqual(store.completedTimers.count, 1)
        XCTAssertEqual(store.activeTimers.count, 0)
    }

    func testSnoozeCompletedTimer() {
        let store = TimerStore(storageURL: nil)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let item = store.addTimer(title: "Stretch", duration: 60, now: t0)

        store.tick(now: t0.addingTimeInterval(60))
        XCTAssertEqual(store.completedTimers.count, 1)

        store.snooze(id: item.id, by: 300, now: t0.addingTimeInterval(70))
        XCTAssertEqual(store.activeTimers.count, 1)
        XCTAssertEqual(store.activeTimers.first?.snoozeCount, 1)
        XCTAssertEqual(store.activeTimers.first?.remaining(at: t0.addingTimeInterval(70)) ?? 0, 300, accuracy: 0.01)
    }

    func testNextExpiringTimerSelectsEarliestRunning() {
        let store = TimerStore(storageURL: nil)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        _ = store.addTimer(title: "Long", duration: 600, now: t0)
        let short = store.addTimer(title: "Short", duration: 120, now: t0)

        XCTAssertEqual(store.nextExpiringTimer(at: t0)?.id, short.id)
    }

    func testPersistenceRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = tempDir.appendingPathComponent("state.json")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store1 = TimerStore(storageURL: fileURL)
        store1.settings.alertSoundName = "Ping"
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        _ = store1.addTimer(title: "Check oven", duration: 900, now: t0)

        let store2 = TimerStore(storageURL: fileURL)
        XCTAssertEqual(store2.timers.count, 1)
        XCTAssertEqual(store2.timers.first?.title, "Check oven")
        XCTAssertEqual(store2.settings.alertSoundName, "Ping")
    }
}
