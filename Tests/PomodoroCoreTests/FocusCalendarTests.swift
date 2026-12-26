import XCTest
@testable import PomodoroCore

final class FocusCalendarTests: XCTestCase {
    private func calendar(_ zone: String = "Asia/Seoul", firstWeekday: Int = 1) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func date(_ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    func testTwelveWeeksEndToday() {
        for (firstWeekday, start, daysThisWeek) in [(1, 4, 6), (2, 5, 5)] {
            let calendar = calendar(firstWeekday: firstWeekday)
            let weeks = FocusCalendar.statistics(endingAt: date(12, 25, 23, 59, in: calendar), sessions: [], calendar: calendar)
            XCTAssertEqual(weeks.map(\.count), Array(repeating: 7, count: 11) + [daysThisWeek])
            XCTAssertEqual(weeks.first?.first?.day, date(10, start, in: calendar))
            XCTAssertEqual(weeks.last?.last?.day, date(12, 25, in: calendar))
        }
    }

    func testEveryDayMatchesItsOwnStatisticsAcrossAClockChangeAndTravel() {
        let calendar = calendar("America/New_York")
        let sessions = (0..<400).map { index in
            SessionRecord(
                phase: index % 5 == 4 ? .shortBreak : .focus,
                duration: Double(300 + index),
                endedAt: date(9, 20, in: calendar).addingTimeInterval(Double(index) * 6 * 3600),
                timeZoneIdentifier: [nil, "America/New_York", "Asia/Seoul", "Pacific/Honolulu"][index / 7 % 4]
            )
        }
        let now = date(12, 25, 12, in: calendar)
        let days = FocusCalendar.statistics(endingAt: now, sessions: sessions, calendar: calendar).flatMap { $0 }
        XCTAssertEqual(days.count, 83)
        XCTAssertEqual(Set(days.map(\.day)).count, 83)
        XCTAssertGreaterThan(days.filter { $0.focusCount > 0 }.count, 70)
        for item in days {
            XCTAssertEqual(item, DailyStatistics(sessions: sessions, day: item.day, calendar: calendar))
        }
    }
}
