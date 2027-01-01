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

    func testOlderPagesReachTheOldestFocusAndNoFurther() {
        let calendar = calendar()
        let now = date(12, 25, 12, in: calendar)
        XCTAssertEqual(FocusCalendar.pageCount(for: [], endingAt: now, calendar: calendar), 1)
        for (month, day, pages) in [(12, 27, 1), (10, 4, 1), (10, 3, 2), (7, 12, 2), (7, 11, 3)] {
            let sessions = [date(month, day, 9, in: calendar), date(12, 25, 9, in: calendar)].sorted().map {
                SessionRecord(phase: .focus, duration: 1500, endedAt: $0, timeZoneIdentifier: "Asia/Seoul")
            }
            XCTAssertEqual(FocusCalendar.pageCount(for: sessions, endingAt: now, calendar: calendar), pages, "\(month)/\(day)")
            guard pages > 1 else { continue }
            let oldest = FocusCalendar.statistics(onPage: pages - 1, endingAt: now, sessions: sessions, calendar: calendar)
            XCTAssertEqual(oldest.map(\.count), Array(repeating: 7, count: 12))
            XCTAssertEqual(oldest.joined().filter { $0.focusCount > 0 }.map(\.day), [date(month, day, in: calendar)])
        }
    }

    func testPagesFollowEachOtherWithoutAGap() {
        let calendar = calendar("America/New_York")
        let now = date(12, 25, 12, in: calendar)
        let days = (0..<3).reversed().flatMap {
            FocusCalendar.statistics(onPage: $0, endingAt: now, sessions: [], calendar: calendar).joined().map(\.day)
        }
        XCTAssertEqual(days.count, 83 + 2 * 84)
        for (day, next) in zip(days, days.dropFirst()) {
            XCTAssertEqual(calendar.date(byAdding: .day, value: 1, to: day), next)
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
