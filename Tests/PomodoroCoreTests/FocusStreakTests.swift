import XCTest
@testable import PomodoroCore

final class FocusStreakTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func focus(_ day: Int, _ hour: Int = 10, _ minute: Int = 0, zone: String? = "Asia/Seoul") -> SessionRecord {
        SessionRecord(phase: .focus, duration: 1500, endedAt: date(day, hour, minute), timeZoneIdentifier: zone)
    }

    private func streak(_ sessions: [SessionRecord], at now: Date, focusesPerDay: Int = 1, skipsWeekends: Bool = false) -> Int {
        FocusStreak.days(
            in: sessions,
            endingAt: now,
            focusesPerDay: focusesPerDay,
            skipsWeekends: skipsWeekends,
            calendar: calendar
        )
    }

    func testCountsDaysInARowIncludingToday() {
        let sessions = [focus(20), focus(22), focus(23), focus(23, 15), focus(24), focus(25)]
        XCTAssertEqual(streak(sessions, at: date(25, 12)), 4)
    }

    func testTodayWithoutFocusKeepsTheStreakUntilTheDayEnds() {
        let sessions = [focus(23), focus(24)]
        XCTAssertEqual(streak(sessions, at: date(25, 23, 59)), 2)
        XCTAssertEqual(streak(sessions, at: date(26, 0)), 0)
    }

    func testNothingOrOnlyBreaksIsNoStreak() {
        XCTAssertEqual(streak([], at: date(25, 12)), 0)
        let rest = SessionRecord(phase: .shortBreak, duration: 300, endedAt: date(25, 10))
        XCTAssertEqual(streak([rest], at: date(25, 12)), 0)
    }

    func testMidnightSplitsDays() {
        XCTAssertEqual(streak([focus(24, 23, 59), focus(25, 0)], at: date(25, 1)), 2)
        XCTAssertEqual(streak([focus(25, 0), focus(25, 23, 59)], at: date(25, 23, 59)), 1)
    }

    func testGoalDecidesWhichDaysCount() {
        let sessions = [focus(22), focus(23, 9), focus(23, 10), focus(24, 9), focus(24, 10), focus(25, 9)]
        XCTAssertEqual(streak(sessions, at: date(25, 12)), 4)
        XCTAssertEqual(streak(sessions, at: date(25, 12), focusesPerDay: 2), 2)
        XCTAssertEqual(streak(sessions + [focus(25, 11)], at: date(25, 12), focusesPerDay: 2), 3)
        XCTAssertEqual(streak(sessions, at: date(25, 12), focusesPerDay: 0), 4)
    }

    func testSessionsKeepTheDayOfThePlaceTheyWereMadeIn() {
        let abroad = focus(25, 9, zone: "America/New_York")
        XCTAssertEqual(streak([focus(23), abroad], at: date(25, 12)), 2)
        XCTAssertEqual(streak([focus(23), focus(25, 9)], at: date(25, 12)), 1)
    }

    func testDaylightSavingDaysCountOnce() throws {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let sessions = try (6...9).map { day in
            SessionRecord(
                phase: .focus,
                duration: 1500,
                endedAt: try XCTUnwrap(newYork.date(from: DateComponents(year: 2026, month: 3, day: day, hour: 23))),
                timeZoneIdentifier: "America/New_York"
            )
        }
        let now = try XCTUnwrap(sessions.last?.endedAt)
        XCTAssertEqual(FocusStreak.days(in: sessions, endingAt: now, calendar: newYork), 4)
    }

    func testWeekendsOffKeepTheStreakOnlyWhenAsked() {
        let sessions = [focus(17), focus(18), focus(21), focus(22), focus(25)]
        XCTAssertEqual(streak(Array(sessions.prefix(4)), at: date(22, 12)), 2)
        XCTAssertEqual(streak(Array(sessions.prefix(4)), at: date(22, 12), skipsWeekends: true), 4)
        XCTAssertEqual(streak(sessions, at: date(25, 12), skipsWeekends: true), 1)
        XCTAssertEqual(streak(sessions, at: date(28, 9), skipsWeekends: true), 1)
        XCTAssertEqual(streak(sessions, at: date(29, 9), skipsWeekends: true), 0)
    }

    func testWeekendDaysWithFocusStillCount() {
        let sessions = [focus(18), focus(19), focus(21)]
        XCTAssertEqual(streak(sessions, at: date(21, 12), skipsWeekends: true), 3)
        XCTAssertEqual(streak(sessions, at: date(20, 12), skipsWeekends: true), 2)
        XCTAssertEqual(streak(sessions, at: date(21, 12)), 1)
    }

    private func longest(_ sessions: [SessionRecord], focusesPerDay: Int = 1, skipsWeekends: Bool = false) -> Int {
        FocusStreak.longest(
            in: sessions,
            focusesPerDay: focusesPerDay,
            skipsWeekends: skipsWeekends,
            calendar: calendar
        )
    }

    func testLongestStreakIsFoundAnywhereInTheRecords() {
        let sessions = [1, 2, 3, 3, 4, 7, 8, 10].map { focus($0) }
        XCTAssertEqual(longest(sessions), 4)
        XCTAssertEqual(longest(sessions.reversed()), 4)
        XCTAssertEqual(longest([]), 0)
        XCTAssertEqual(longest([SessionRecord(phase: .longBreak, duration: 900, endedAt: date(1, 9))]), 0)
        XCTAssertEqual(longest(sessions, focusesPerDay: 2), 1)
    }

    func testLongestStreakSkipsOnlyWeekendsWhenAsked() {
        let sessions = [10, 11, 14, 15, 17, 18, 20, 21].map { focus($0) }
        XCTAssertEqual(longest(sessions), 2)
        XCTAssertEqual(longest(sessions, skipsWeekends: true), 4)
        XCTAssertEqual(longest(Array(sessions.prefix(4)), skipsWeekends: true), 4)
    }

    func testCurrentStreakIsNeverLongerThanTheLongest() {
        let sessions = [17, 18, 19, 21, 22, 23, 24, 25].map { focus($0) }
        for skips in [false, true] {
            XCTAssertEqual(longest(sessions, skipsWeekends: skips), streak(sessions, at: date(25, 12), skipsWeekends: skips))
        }
    }

    func testLongStreakIsCountedToItsStart() throws {
        let now = date(25, 12)
        let sessions = try (0..<400).reversed().map { offset in
            SessionRecord(
                phase: .focus,
                duration: 1500,
                endedAt: try XCTUnwrap(calendar.date(byAdding: .day, value: -offset, to: now)),
                timeZoneIdentifier: "Asia/Seoul"
            )
        }
        XCTAssertEqual(streak(sessions, at: now), 400)
    }
}
