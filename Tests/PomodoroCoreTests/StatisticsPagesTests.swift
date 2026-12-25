import XCTest
@testable import PomodoroCore

final class StatisticsPagesTests: XCTestCase {
    private func calendar(_ zone: String = "Asia/Seoul") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func date(
        _ day: Int,
        _ hour: Int,
        _ minute: Int = 0,
        _ second: Int = 0,
        month: Int = 12,
        zone: String = "Asia/Seoul"
    ) -> Date {
        calendar(zone).date(from: DateComponents(
            year: 2026, month: month, day: day, hour: hour, minute: minute, second: second
        ))!
    }

    private func focus(_ endedAt: Date, zone: String? = nil) -> SessionRecord {
        SessionRecord(phase: .focus, duration: 1500, endedAt: endedAt, timeZoneIdentifier: zone)
    }

    private func count(_ sessions: [SessionRecord], _ now: Date) -> Int {
        StatisticsPages.count(for: sessions, endingAt: now, calendar: calendar())
    }

    private func page(_ page: Int, _ sessions: [SessionRecord], _ now: Date) -> [DailyStatistics] {
        StatisticsPages.statistics(onPage: page, endingAt: now, sessions: sessions, calendar: calendar())
    }

    func testThereIsOnePageWithoutOlderFocus() {
        let now = date(25, 12)
        XCTAssertEqual(count([], now), 1)
        XCTAssertEqual(count([SessionRecord(phase: .shortBreak, duration: 300, endedAt: date(1, 9))], now), 1)
        XCTAssertEqual(count([focus(date(27, 9))], now), 1)
        XCTAssertEqual(page(0, [], now).map(\.focusCount), Array(repeating: 0, count: 7))
    }

    func testPagesReachTheOldestFocusAndNoFurther() {
        let now = date(25, 12)
        for (day, pages) in [(19, 1), (18, 2), (12, 2), (11, 3)] {
            let sessions = [focus(date(25, 9)), focus(date(day, 23, 59, 59))]
            XCTAssertEqual(count(sessions, now), pages, "day \(day)")
            XCTAssertEqual(page(pages - 1, sessions, now).map(\.focusCount).reduce(0, +), pages == 1 ? 2 : 1)
        }
    }

    func testEveryFocusIsOnExactlyOnePage() {
        let now = date(25, 0, 0, 1)
        let sessions = (0..<30).map { focus(now - Double($0) * 24 * 3600) }
        let pages = (0..<count(sessions, now)).map { page($0, sessions, now) }
        XCTAssertEqual(pages.count, 5)
        XCTAssertEqual(pages.map { $0.map(\.focusCount).reduce(0, +) }, [7, 7, 7, 7, 2])
        XCTAssertEqual(Set(pages.flatMap { $0 }.map(\.day)).count, 35)
    }

    func testWeekWithoutRecordsStaysEmptyBetweenOthers() {
        let now = date(25, 12)
        let sessions = [focus(date(25, 9)), focus(date(5, 9))]
        XCTAssertEqual(count(sessions, now), 3)
        let empty = page(1, sessions, now)
        XCTAssertEqual(empty.map(\.day), (12...18).map { date($0, 0) })
        XCTAssertEqual(DailyStatistics.summary(of: empty), "0 sessions, 0 min")
        XCTAssertEqual(DailyStatistics.summary(of: page(2, sessions, now)), "1 session, 25 min")
    }

    func testSessionFromAnotherTimeZoneKeepsItsOwnDay() {
        let now = date(25, 12)
        let seoul = focus(date(19, 0, 30), zone: "Asia/Seoul")
        let losAngeles = focus(date(18, 23, 30, zone: "America/Los_Angeles"), zone: "America/Los_Angeles")
        XCTAssertGreaterThan(losAngeles.endedAt, seoul.endedAt)
        XCTAssertEqual(count([seoul], now), 1)
        XCTAssertEqual(count([seoul, losAngeles], now), 2)
        XCTAssertEqual(page(0, [seoul, losAngeles], now).first?.focusCount, 1)
        XCTAssertEqual(page(1, [seoul, losAngeles], now).last?.focusCount, 1)
    }

    func testPagesMoveOnAtMidnight() {
        let sessions = [focus(date(19, 10))]
        XCTAssertEqual(count(sessions, date(25, 23, 59, 59)), 1)
        XCTAssertEqual(page(0, sessions, date(25, 23, 59, 59)).first?.focusCount, 1)
        XCTAssertEqual(count(sessions, date(26, 0)), 2)
        XCTAssertEqual(page(0, sessions, date(26, 0)).map(\.focusCount), Array(repeating: 0, count: 7))
        XCTAssertEqual(page(1, sessions, date(26, 0)).last?.focusCount, 1)
    }

    func testClockChangeKeepsWholeDays() {
        let zone = "America/New_York"
        let now = date(10, 0, 30, month: 11, zone: zone)
        let sessions = [focus(date(28, 23, 30, month: 10, zone: zone)), focus(date(1, 23, 59, month: 11, zone: zone))]
        XCTAssertEqual(StatisticsPages.count(for: sessions, endingAt: now, calendar: calendar(zone)), 2)
        let earlier = StatisticsPages.statistics(onPage: 1, endingAt: now, sessions: sessions, calendar: calendar(zone))
        XCTAssertEqual(earlier.map(\.focusCount), [1, 0, 0, 0, 1, 0, 0])
    }
}
