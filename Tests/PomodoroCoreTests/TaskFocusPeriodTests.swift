import XCTest
@testable import PomodoroCore

final class TaskFocusPeriodTests: XCTestCase {
    private let now = 28

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func date(_ day: Int, month: Int = 12, _ hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func data(_ dates: [Date], phase: SessionPhase = .focus) -> TrackerData {
        TrackerData(sessions: dates.map { date in
            SessionRecord(phase: phase, duration: 1500, endedAt: date)
        })
    }

    private func lastDay(_ data: TrackerData) -> (end: Date, name: String) {
        let period = TaskFocusPeriod.lastDay
        return (
            period.end(in: data, now: date(now), calendar: calendar),
            period.name(in: data, now: date(now), locale: Locale(identifier: "en_US"), calendar: calendar)
        )
    }

    func testYesterdayIsTheLastDayWhenItHadFocus() {
        let found = lastDay(data([date(25), date(27), date(28, 9)]))
        XCTAssertEqual(found.end, date(27, 0))
        XCTAssertEqual(found.name, "Yesterday")
    }

    func testOnMondayTheLastDayIsFriday() {
        let found = lastDay(data([date(24), date(25, 9), date(25, 18), date(28, 9)]))
        XCTAssertEqual(found.end, date(25, 0))
        XCTAssertEqual(found.name, "Friday")
    }

    func testAnOlderDayIsNamedByItsDate() {
        XCTAssertEqual(lastDay(data([date(22)])).name, "Tuesday")
        XCTAssertEqual(lastDay(data([date(21)])).name, "Dec 21")
        XCTAssertEqual(lastDay(data([date(30, month: 11)])).name, "Nov 30")
    }

    func testBreaksAndTodayDoNotCount() {
        XCTAssertEqual(lastDay(data([date(25)], phase: .shortBreak)).name, "Yesterday")
        XCTAssertEqual(lastDay(data([date(28, 9)])).end, date(27, 0))
        XCTAssertEqual(lastDay(data([])).end, date(27, 0))
    }

    func testOtherPeriodsEndNow() {
        for period in TaskFocusPeriod.allCases where period != .lastDay {
            XCTAssertEqual(period.end(in: data([date(25)]), now: date(now), calendar: calendar), date(now))
        }
        XCTAssertEqual(TaskFocusPeriod.allCases.map(\.days), [1, 1, 7, 30])
    }
}
