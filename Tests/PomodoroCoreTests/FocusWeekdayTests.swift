import XCTest
@testable import PomodoroCore

final class FocusWeekdayTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func day(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day))!
    }

    private func weekday(_ minutes: [Int: Double], until last: Int) -> FocusWeekday? {
        let days = (1...last).map { number in
            DailyStatistics(day: day(number), focusCount: minutes[number] == nil ? 0 : 1, focusTime: (minutes[number] ?? 0) * 60)
        }
        return FocusWeekday(weeks: [Array(days.prefix(7)), Array(days.dropFirst(7))], calendar: calendar)
    }

    func testFindsTheWeekdayWithTheHighestAverage() throws {
        let best = try XCTUnwrap(weekday([1: 100, 2: 90, 8: 50, 9: 90, 15: 60, 16: 90], until: 17))
        XCTAssertEqual(best.averageTime, 90 * 60)
        XCTAssertEqual(
            best.text(locale: Locale(identifier: "en_US"), timeZone: calendar.timeZone),
            "Most focus on Wednesday, 1 h 30 min on average"
        )
    }

    func testDaysWithoutFocusLowerTheAverage() throws {
        let best = try XCTUnwrap(weekday([1: 120, 2: 50, 9: 50, 16: 50], until: 17))
        XCTAssertEqual(calendar.component(.weekday, from: best.day), 4)
    }

    func testTodayIsLeftOutBecauseItIsNotOver() throws {
        let best = try XCTUnwrap(weekday([1: 30, 17: 600], until: 17))
        XCTAssertEqual(calendar.component(.weekday, from: best.day), 3)
    }

    func testNeedsTwoWeeksSinceTheFirstFocus() {
        XCTAssertNil(weekday([4: 60, 9: 60], until: 17))
        XCTAssertNotNil(weekday([3: 60, 9: 60], until: 17))
        XCTAssertNil(weekday([:], until: 17))
        XCTAssertNil(FocusWeekday(weeks: [], calendar: calendar))
    }
}
