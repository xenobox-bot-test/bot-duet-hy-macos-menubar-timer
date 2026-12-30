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
        for period in [TaskFocusPeriod.today, .thisWeek, .week, .month, .thisMonth] {
            XCTAssertEqual(period.end(in: data([date(25)]), now: date(now), calendar: calendar), date(now))
        }
        let days = [TaskFocusPeriod.today, .lastDay, .week, .month].map { $0.days(endingAt: date(now), calendar: calendar) }
        XCTAssertEqual(days, [1, 1, 7, 30])
    }

    private func weeks(startingOn firstWeekday: Int, at now: Date) -> [[Int]] {
        var calendar = calendar
        calendar.firstWeekday = firstWeekday
        let data = data((14...28).map { date($0) })
        return [TaskFocusPeriod.thisWeek, .lastWeek].map { period in
            let end = period.end(in: data, now: now, calendar: calendar)
            let days = period.days(endingAt: end, calendar: calendar)
            let focused = TaskFocus.breakdown(of: data, days: days, endingAt: end, calendar: calendar).map(\.focusCount)
            return [calendar.component(.day, from: end), days] + focused
        }
    }

    func testWeeksStartOnTheFirstWeekdayOfTheCalendar() {
        XCTAssertEqual(weeks(startingOn: 2, at: date(27)), [[27, 7, 7], [20, 7, 7]])
        XCTAssertEqual(weeks(startingOn: 2, at: date(28)), [[28, 1, 1], [27, 7, 7]])
        XCTAssertEqual(weeks(startingOn: 1, at: date(28)), [[28, 2, 2], [26, 7, 7]])
    }

    func testWeekNames() {
        let names = [TaskFocusPeriod.thisWeek, .lastWeek].map { period in
            period.name(in: data([]), now: date(28), locale: Locale(identifier: "en_US"), calendar: calendar)
        }
        XCTAssertEqual(names, ["This week", "Last week"])
    }

    private func month(_ period: TaskFocusPeriod, at now: Date) -> (name: String, days: Int, end: Date) {
        let end = period.end(in: data([]), now: now, calendar: calendar)
        let name = period.name(in: data([]), now: now, locale: Locale(identifier: "en_US"), calendar: calendar)
        return (name, period.days(endingAt: end, calendar: calendar), end)
    }

    func testThisMonthRunsFromItsFirstDayUntilNow() {
        let december = month(.thisMonth, at: date(28))
        XCTAssertEqual(december.name, "December")
        XCTAssertEqual(december.days, 28)
        XCTAssertEqual(month(.thisMonth, at: date(1)).days, 1)
    }

    func testLastMonthIsWhole() {
        let november = month(.lastMonth, at: date(28))
        XCTAssertEqual(november.name, "November")
        XCTAssertEqual(november.days, 30)
        XCTAssertEqual(november.end, date(30, month: 11, 0))
        XCTAssertEqual(month(.lastMonth, at: date(31, month: 3)).days, 28)
        let january = month(.lastMonth, at: date(5, month: 1))
        XCTAssertEqual(january.name, "December 2025")
        XCTAssertEqual(january.days, 31)
    }

    func testMonthsKeepTheirOwnSessions() {
        let data = data([date(31, month: 10), date(1, month: 11, 0), date(30, month: 11, 23), date(1), date(28, 9)])
        let counts = [TaskFocusPeriod.thisMonth, .lastMonth].map { period in
            let end = period.end(in: data, now: date(28), calendar: calendar)
            let days = period.days(endingAt: end, calendar: calendar)
            return TaskFocus.breakdown(of: data, days: days, endingAt: end, calendar: calendar).map(\.focusCount)
        }
        XCTAssertEqual(counts, [[2], [2]])
    }
}
