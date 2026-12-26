import XCTest
@testable import PomodoroCore

final class DailyStatisticsTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(
            year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second
        ))!
    }

    func testCountsOnlyFocusOfTheSameDay() {
        let sessions = [
            SessionRecord(phase: .focus, duration: 1500, endedAt: date(24, 23, 59, 59)),
            SessionRecord(phase: .focus, duration: 1500, endedAt: date(25, 0)),
            SessionRecord(phase: .shortBreak, duration: 300, endedAt: date(25, 1)),
            SessionRecord(phase: .focus, duration: 600, endedAt: date(25, 14))
        ]
        let statistics = DailyStatistics(sessions: sessions, day: date(25, 9), calendar: calendar)
        XCTAssertEqual(statistics.day, date(25, 0))
        XCTAssertEqual(statistics.focusCount, 2)
        XCTAssertEqual(statistics.focusTime, 2100)
    }

    func testSummaryUsesSingularForOneSession() {
        let session = SessionRecord(phase: .focus, duration: 1500, endedAt: date(25, 10))
        let empty = DailyStatistics(sessions: [], day: date(25, 12), calendar: calendar)
        let one = DailyStatistics(sessions: [session], day: date(25, 12), calendar: calendar)
        let two = DailyStatistics(sessions: [session, session], day: date(25, 12), calendar: calendar)
        XCTAssertEqual(empty.summary(), "0 sessions, 0 min")
        XCTAssertEqual(one.summary(), "1 session, 25 min")
        XCTAssertEqual(two.summary(), "2 sessions, 50 min")
    }

    func testLongFocusIsWrittenInHoursAndMinutes() {
        func summary(_ minutes: Double) -> String {
            let session = SessionRecord(phase: .focus, duration: minutes * 60, endedAt: date(25, 9))
            return DailyStatistics(sessions: [session], day: date(25, 12), calendar: calendar).summary()
        }
        XCTAssertEqual(summary(59.99), "1 session, 59 min")
        XCTAssertEqual(summary(60), "1 session, 1 h")
        XCTAssertEqual(summary(61), "1 session, 1 h 1 min")
        XCTAssertEqual(summary(1250), "1 session, 20 h 50 min")
    }

    func testWeekIsComparedWithTheOneBefore() {
        func days(_ minutes: Double...) -> [DailyStatistics] {
            minutes.map {
                let session = SessionRecord(phase: .focus, duration: $0 * 60, endedAt: date(25, 9))
                return DailyStatistics(sessions: [session], day: date(25, 12), calendar: calendar)
            }
        }
        func comparison(_ now: [DailyStatistics], _ earlier: [DailyStatistics]) -> String? {
            DailyStatistics.comparison(of: now, with: earlier)
        }
        XCTAssertEqual(comparison(days(100, 50), days(60)), "1 h 30 min more than the 7 days before")
        XCTAssertEqual(comparison(days(25), days(25, 25)), "25 min less than the 7 days before")
        XCTAssertEqual(comparison(days(25, 25), days(50)), "Same as the 7 days before")
        XCTAssertNil(comparison(days(25), days(0)))
        XCTAssertNil(comparison(days(0), days(25)))
    }

    func testSessionsStayOnTheDayTheyEndedAfterTravel() {
        let sessions = [
            SessionRecord(
                phase: .focus,
                duration: 1500,
                endedAt: date(25, 9),
                timeZoneIdentifier: "Asia/Seoul"
            )
        ]
        var newYork = calendar
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        let landed = newYork.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 12))!
        let days = DailyStatistics.recentDays(2, endingAt: landed, sessions: sessions, calendar: newYork)
        XCTAssertEqual(days.map(\.focusCount), [0, 1])
    }

    func testSessionsWithoutATimeZoneUseTheCurrentOne() {
        let session = SessionRecord(phase: .focus, duration: 1500, endedAt: date(25, 0))
        XCTAssertEqual(DailyStatistics(sessions: [session], day: date(25, 12), calendar: calendar).focusCount, 1)
        XCTAssertEqual(DailyStatistics(sessions: [session], day: date(24, 12), calendar: calendar).focusCount, 0)
    }

    func testDayWithClockChangeKeepsMidnightBoundaries() {
        var newYork = calendar
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        func local(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
            newYork.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
        }
        let sessions = [local(1, 0, 1), local(1, 23, 59), local(2, 0, 0)].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: $0)
        }
        let days = DailyStatistics.recentDays(3, endingAt: local(2, 9, 0), sessions: sessions, calendar: newYork)
        XCTAssertEqual(days.map(\.focusCount), [0, 2, 1])
    }

    func testRecentDaysAreOldestFirstAndIncludeEmptyDays() {
        let sessions = [
            SessionRecord(phase: .focus, duration: 1500, endedAt: date(23, 10)),
            SessionRecord(phase: .focus, duration: 1500, endedAt: date(25, 10))
        ]
        let days = DailyStatistics.recentDays(3, endingAt: date(25, 12), sessions: sessions, calendar: calendar)
        XCTAssertEqual(days.map(\.day), [date(23, 0), date(24, 0), date(25, 0)])
        XCTAssertEqual(days.map(\.focusCount), [1, 0, 1])
    }
}
