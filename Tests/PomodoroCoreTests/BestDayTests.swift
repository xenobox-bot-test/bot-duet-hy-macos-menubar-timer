import XCTest
@testable import PomodoroCore

final class BestDayTests: XCTestCase {
    private let locale = Locale(identifier: "en_US")
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int = 12, month: Int = 12, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func focus(_ minutes: Double, at end: Date, phase: SessionPhase = .focus) -> SessionRecord {
        SessionRecord(phase: phase, duration: minutes * 60, endedAt: end, timeZoneIdentifier: "Asia/Seoul")
    }

    func testAddsUpEachDayAndIgnoresBreaks() throws {
        let sessions = [
            focus(50, at: date(1, 9)), focus(50, at: date(1, 15)), focus(90, at: date(2)),
            focus(300, at: date(3), phase: .longBreak), focus(25, at: date(3))
        ]
        let best = try XCTUnwrap(BestDay(sessions: sessions, calendar: calendar))
        XCTAssertEqual(best.day, date(1, 0))
        XCTAssertEqual(best.text(now: date(5), locale: locale, calendar: calendar), "Best day: Dec 1, 1 h 40 min")
        XCTAssertEqual(best.text(now: date(1, 23), locale: locale, calendar: calendar), "Best day: today, 1 h 40 min")
    }

    func testAnEarlierYearIsNamed() throws {
        let sessions = [focus(120, at: date(30, month: 4, year: 2025)), focus(25, at: date(1)), focus(25, at: date(2))]
        let best = try XCTUnwrap(BestDay(sessions: sessions, calendar: calendar))
        XCTAssertEqual(best.text(now: date(2), locale: locale, calendar: calendar), "Best day: Apr 30, 2025, 2 h")
    }

    func testTheLatestOfTwoEqualDaysWins() throws {
        let sessions = [focus(60, at: date(1)), focus(60, at: date(4)), focus(25, at: date(3))]
        XCTAssertEqual(BestDay(sessions: sessions, calendar: calendar)?.day, date(4, 0))
        XCTAssertEqual(BestDay(sessions: sessions.reversed(), calendar: calendar)?.day, date(4, 0))
    }

    func testNeedsThreeDaysWithFocus() {
        let sessions = [focus(60, at: date(1)), focus(60, at: date(2)), focus(60, at: date(2, 15))]
        XCTAssertNil(BestDay(sessions: sessions, calendar: calendar))
        XCTAssertNil(BestDay(sessions: [], calendar: calendar))
        XCTAssertNotNil(BestDay(sessions: sessions + [focus(25, at: date(3))], calendar: calendar))
    }
}
