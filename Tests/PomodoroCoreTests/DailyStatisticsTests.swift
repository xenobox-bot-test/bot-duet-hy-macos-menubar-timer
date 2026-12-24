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
        XCTAssertEqual(empty.summary, "0 sessions, 0 min")
        XCTAssertEqual(one.summary, "1 session, 25 min")
        XCTAssertEqual(two.summary, "2 sessions, 50 min")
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
