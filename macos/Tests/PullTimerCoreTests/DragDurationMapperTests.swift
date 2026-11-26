import XCTest
@testable import PullTimerCore

final class DragDurationMapperTests: XCTestCase {
    func testDeadZoneReturnsNilDuration() {
        let reading0 = DragDurationMapper.reading(forDistance: 0)
        XCTAssertNil(reading0.duration)
        XCTAssertFalse(reading0.isArmed)

        let reading21 = DragDurationMapper.reading(forDistance: 21.9)
        XCTAssertNil(reading21.duration)
        XCTAssertFalse(reading21.isArmed)
    }

    func testFineBandMapsOneToFifteenMinutes() {
        let start = DragDurationMapper.reading(forDistance: 22.0)
        XCTAssertEqual(start.duration, 60) // 1 min
        XCTAssertTrue(start.isArmed)

        let end = DragDurationMapper.reading(forDistance: 139.9)
        XCTAssertEqual(end.duration, 15 * 60) // 15 min
    }

    func testMediumBandMapsFiveMinuteSteps() {
        let mid = DragDurationMapper.reading(forDistance: 210.0)
        XCTAssertNotNil(mid.duration)
        let mins = Int((mid.duration ?? 0) / 60)
        XCTAssertEqual(mins % 5, 0)
        XCTAssertGreaterThanOrEqual(mins, 15)
        XCTAssertLessThanOrEqual(mins, 60)
    }

    func testLongBandRespectsMaxHours() {
        let max12 = DragDurationMapper.reading(forDistance: 1000, maxHours: 12)
        XCTAssertEqual(max12.duration, 12 * 3600)
        XCTAssertEqual(max12.tension, 1.0)

        let max4 = DragDurationMapper.reading(forDistance: 1000, maxHours: 4)
        XCTAssertEqual(max4.duration, 4 * 3600)
    }

    func testDurationFormatter() {
        XCTAssertEqual(DurationFormatter.menuBarCountdown(65), "01:05")
        XCTAssertEqual(DurationFormatter.menuBarCountdown(3661), "1:01:01")
        XCTAssertEqual(DurationFormatter.humanReadable(60), "1 min")
        XCTAssertEqual(DurationFormatter.humanReadable(3600), "1 hr")
        XCTAssertEqual(DurationFormatter.humanReadable(5400), "1 hr 30 min")
        XCTAssertEqual(DurationFormatter.humanReadable(7200), "2 hrs")
    }
}
