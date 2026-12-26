import XCTest
@testable import PomodoroCore

final class DayTimelineTests: XCTestCase {
    private let midnight = Date(timeIntervalSinceReferenceDate: 9_000 * 86_400)
    private let locale = Locale(identifier: "en_GB")

    private func session(
        _ phase: SessionPhase = .focus,
        endedAt hour: Double,
        minutes: Double = 30,
        _ zone: String? = nil
    ) -> SessionRecord {
        SessionRecord(phase: phase, duration: minutes * 60, endedAt: midnight + hour * 3600, timeZoneIdentifier: zone)
    }

    private func timeline(_ sessions: [SessionRecord]) -> DayTimeline? {
        DayTimeline(sessions: sessions, timeZone: .gmt)
    }

    func testPlacesSessionsBetweenTheFirstStartAndTheLastEnd() throws {
        let day = try XCTUnwrap(timeline([session(endedAt: 11), session(.shortBreak, endedAt: 9.75, minutes: 15), session(endedAt: 9.5)]))
        XCTAssertEqual(day.blocks, [
            DayTimeline.Block(phase: .focus, position: 0, length: 0.25),
            DayTimeline.Block(phase: .shortBreak, position: 0.25, length: 0.125),
            DayTimeline.Block(phase: .focus, position: 0.75, length: 0.25)
        ])
        XCTAssertEqual(day.startText(locale: locale), "09:00")
        XCTAssertEqual(day.endText(locale: locale), "11:00")
    }

    func testStartsAtMidnightWhenASessionBeganTheDayBefore() throws {
        let day = try XCTUnwrap(timeline([session(endedAt: 0.25), session(endedAt: 1)]))
        XCTAssertEqual(day.blocks.map(\.position), [0, 0.5])
        XCTAssertEqual(day.blocks.map(\.length), [0.25, 0.5])
        XCTAssertEqual(day.startText(locale: locale), "00:00")
    }

    func testUsesTheClockOfThePlaceTheSessionWasMadeIn() throws {
        let day = try XCTUnwrap(timeline([session(endedAt: 1, "Asia/Seoul"), session(endedAt: 3, "Asia/Seoul")]))
        XCTAssertEqual(day.startText(locale: locale), "09:30")
        XCTAssertEqual(day.endText(locale: locale), "12:00")
    }

    func testNeedsTwoSessions() {
        XCTAssertNil(timeline([]))
        XCTAssertNil(timeline([session(endedAt: 10)]))
        XCTAssertNil(timeline([session(endedAt: 0), session(endedAt: 10)]))
    }

    func testLongestDayStaysInsideTheBand() throws {
        let day = try XCTUnwrap(timeline((1...47).map { session(endedAt: Double($0) / 2) }))
        XCTAssertEqual(day.blocks.count, 47)
        XCTAssertTrue(day.blocks.allSatisfy { $0.position >= 0 && $0.position + $0.length <= 1.000_001 })
    }
}
