import XCTest
@testable import PomodoroCore

final class FocusHoursTests: XCTestCase {
    private let day = Date(timeIntervalSinceReferenceDate: 800_000_000 - 800_000_000.truncatingRemainder(dividingBy: 86_400))

    private func session(_ hour: Double, minutes: Double = 25, daysAgo: Double = 1, _ zone: String? = nil) -> SessionRecord {
        SessionRecord(
            phase: .focus,
            duration: minutes * 60,
            endedAt: day - daysAgo * 86_400 + hour * 3600,
            timeZoneIdentifier: zone
        )
    }

    private func hours(_ sessions: [SessionRecord], days: Double = 84) -> FocusHours? {
        FocusHours(sessions: sessions, from: day - days * 86_400, to: day, timeZone: .gmt)
    }

    func testFindsTheTwoHoursWithTheMostFocus() {
        let sessions = [session(9.5, daysAgo: 3), session(10.5, daysAgo: 3), session(15, daysAgo: 2), session(10, daysAgo: 1)]
        XCTAssertEqual(hours(sessions)?.start, 9)
    }

    func testLongSessionCountsInEveryHourItCovers() {
        let sessions = [session(12.5, minutes: 180, daysAgo: 3), session(11, minutes: 5, daysAgo: 2), session(20, daysAgo: 1)]
        XCTAssertEqual(hours(sessions)?.start, 10)
    }

    func testAddsUpTheFocusOfEveryHour() throws {
        let sessions = [session(12.5, minutes: 180, daysAgo: 3), session(11, minutes: 5, daysAgo: 2), session(0.25, minutes: 30, daysAgo: 1)]
        let found = try XCTUnwrap(hours(sessions))
        let minutes = found.totals.map { Int($0 / 60) }
        XCTAssertEqual(minutes.count, 24)
        XCTAssertEqual(minutes.enumerated().filter { $0.element > 0 }.map(\.offset), [0, 9, 10, 11, 12, 23])
        XCTAssertEqual(minutes.filter { $0 > 0 }, [15, 30, 65, 60, 30, 15])
        XCTAssertEqual((0..<24).filter(found.isMostCommon), [10, 11])
    }

    func testHoursCanCrossMidnight() {
        let sessions = [session(24, minutes: 50, daysAgo: 4), session(25, minutes: 50, daysAgo: 3), session(15, daysAgo: 1)]
        XCTAssertEqual(hours(sessions)?.start, 23)
        let single = [session(0.25, minutes: 30, daysAgo: 3), session(0.25, minutes: 30, daysAgo: 2), session(0.25, minutes: 30, daysAgo: 1)]
        XCTAssertEqual(hours(single)?.start, 23)
    }

    func testUsesTheHourWhereTheSessionHappened() {
        let sessions = [session(1, daysAgo: 3, "Asia/Seoul"), session(1, daysAgo: 2, "Asia/Seoul"), session(1, daysAgo: 1, "Asia/Seoul")]
        XCTAssertEqual(hours(sessions)?.start, 9)
    }

    func testNeedsThreeFocusSessionsInThePeriod() {
        let two = [session(10, daysAgo: 2), session(10, daysAgo: 1)]
        XCTAssertNil(hours([]))
        XCTAssertNil(hours(two))
        XCTAssertNil(hours([session(10, daysAgo: 90)] + two))
        XCTAssertNil(hours(two + [SessionRecord(phase: .shortBreak, duration: 300, endedAt: day - 60)]))
        XCTAssertNotNil(hours([session(10, daysAgo: 3)] + two))
    }

    func testTextNamesTheHoursInTheReadersWay() throws {
        let late = [session(24, minutes: 50, daysAgo: 4), session(25, minutes: 50, daysAgo: 3), session(24, daysAgo: 1)]
        let text = try XCTUnwrap(hours(late)).text(locale: Locale(identifier: "en_US"))
        XCTAssertEqual(text.replacingOccurrences(of: "\u{202F}", with: " "), "Most focus between 11 PM and 1 AM")
    }
}
