import XCTest
@testable import PomodoroCore

final class SessionLogDaysTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func focus(_ day: Int, _ hour: Int = 10, _ minute: Int = 0, zone: String? = "Asia/Seoul") -> SessionRecord {
        SessionRecord(phase: .focus, duration: 1500, endedAt: date(day, hour, minute), timeZoneIdentifier: zone)
    }

    private func previous(_ day: Date?, _ sessions: [SessionRecord]) -> Date? {
        SessionLogDays.previous(before: day, in: sessions, calendar: calendar)
    }

    private func next(_ day: Date, _ sessions: [SessionRecord]) -> Date? {
        SessionLogDays.next(after: day, in: sessions, calendar: calendar)
    }

    func testTurnsOnlyToDaysWithSessions() {
        let sessions = [focus(1), focus(10, 9), focus(10, 23, 59), focus(11, 0), focus(25)]
        XCTAssertEqual(previous(nil, sessions), date(25))
        XCTAssertEqual(previous(date(25), sessions), date(11))
        XCTAssertEqual(previous(date(11), sessions), date(10))
        XCTAssertEqual(previous(date(10), sessions), date(1))
        XCTAssertNil(previous(date(1), sessions))
        XCTAssertEqual(next(date(1), sessions), date(10))
        XCTAssertEqual(next(date(10), sessions), date(11))
        XCTAssertEqual(next(date(11), sessions), date(25))
        XCTAssertNil(next(date(25), sessions))
    }

    func testADayWithoutSessionsStillHasNeighbors() {
        let sessions = [focus(1), focus(25)]
        XCTAssertEqual(previous(date(12), sessions), date(1))
        XCTAssertEqual(next(date(12), sessions), date(25))
        XCTAssertNil(previous(nil, []))
    }

    func testDayHoldsAllItsSessionsHoweverMany() {
        let many = (0..<120).map { focus(10, 8, $0) }
        let sessions = [focus(9)] + many + [focus(11)]
        XCTAssertEqual(SessionLogDays.indices(on: date(10), in: sessions, calendar: calendar), Array(1...120))
        XCTAssertEqual(SessionLogDays.indices(on: date(12), in: sessions, calendar: calendar), [])
    }

    func testSessionsKeepTheDayOfThePlaceTheyWereMadeIn() {
        let sessions = [focus(24, 20), focus(25, 9, zone: "America/New_York"), focus(25, 9, 30)]
        XCTAssertEqual(SessionLogDays.indices(on: date(24), in: sessions, calendar: calendar), [0, 1])
        XCTAssertEqual(SessionLogDays.indices(on: date(25), in: sessions, calendar: calendar), [2])
        XCTAssertEqual(previous(date(25), sessions), date(24))
        XCTAssertEqual(next(date(24), sessions), date(25))
    }
}
