import XCTest
@testable import PomodoroCore

final class ExportPeriodTests: XCTestCase {
    private func calendar(_ zone: String = "Asia/Seoul") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func date(
        _ month: Int,
        _ day: Int,
        _ hour: Int,
        _ minute: Int = 0,
        _ second: Int = 0,
        zone: String = "Asia/Seoul"
    ) -> Date {
        calendar(zone).date(from: DateComponents(
            year: 2026, month: month, day: day, hour: hour, minute: minute, second: second
        ))!
    }

    private func session(_ endedAt: Date, zone: String? = nil, phase: SessionPhase = .focus) -> SessionRecord {
        SessionRecord(phase: phase, duration: 1500, endedAt: endedAt, timeZoneIdentifier: zone)
    }

    private func ends(_ period: ExportPeriod, _ sessions: [SessionRecord], _ now: Date) -> [Date] {
        period.records(from: TrackerData(sessions: sessions), endingAt: now, calendar: calendar())
            .sessions.map(\.endedAt)
    }

    func testAllKeepsEveryRecordAsBefore() {
        let task = TaskItem(title: "Write report")
        let data = TrackerData(
            tasks: [task],
            sessions: [session(date(1, 1, 0)), session(date(12, 25, 9), phase: .longBreak), session(date(12, 31, 9))]
        )
        let records = ExportPeriod.all.records(from: data, endingAt: date(12, 25, 12), calendar: calendar())
        XCTAssertEqual(records, data)
        XCTAssertEqual(SessionCSV.fileContents(from: records), SessionCSV.fileContents(from: data))
        XCTAssertEqual(ExportPeriod.allCases.first, .all)
    }

    func testPeriodsStartAtMidnightOfTheirFirstDay() {
        for (period, month, day) in [(ExportPeriod.last7Days, 12, 19), (.last30Days, 11, 26)] {
            let start = date(month, day, 0)
            let sessions = [session(start - 1), session(start), session(date(12, 25, 9), phase: .shortBreak)]
            for now in [date(12, 25, 0), date(12, 25, 23, 59, 59)] {
                XCTAssertEqual(ends(period, sessions, now), [start, date(12, 25, 9)])
            }
            XCTAssertEqual(ends(period, sessions, date(12, 26, 0)), [date(12, 25, 9)])
        }
    }

    func testSessionsFromOtherTimeZonesCountOnTheirOwnDay() {
        let now = date(12, 25, 12)
        let losAngeles = "America/Los_Angeles"
        let before = session(date(12, 18, 23, 59, zone: losAngeles), zone: losAngeles)
        let after = session(date(12, 19, 0, 0, zone: losAngeles), zone: losAngeles)
        let auckland = session(date(12, 19, 0, 30, zone: "Pacific/Auckland"), zone: "Pacific/Auckland")
        XCTAssertGreaterThan(before.endedAt, date(12, 19, 0))
        XCTAssertLessThan(auckland.endedAt, date(12, 19, 0))
        XCTAssertEqual(ends(.last7Days, [before, after, auckland], now), [after.endedAt, auckland.endedAt])
    }

    func testSessionThatEndedOnALaterDayElsewhereIsKept() {
        let seoul = session(date(12, 26, 1), zone: "Asia/Seoul")
        let records = ExportPeriod.last7Days.records(
            from: TrackerData(sessions: [seoul]),
            endingAt: seoul.endedAt + 60,
            calendar: calendar("America/Los_Angeles")
        )
        XCTAssertEqual(records.sessions, [seoul])
    }

    func testTaskNamesStayInAShorterExport() {
        let task = TaskItem(title: "Write report")
        let sessions = [date(1, 1, 9), date(12, 25, 9)].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: $0, taskID: task.id, timeZoneIdentifier: "Asia/Seoul")
        }
        let records = ExportPeriod.last30Days.records(
            from: TrackerData(tasks: [task], sessions: sessions),
            endingAt: date(12, 25, 12),
            calendar: calendar()
        )
        XCTAssertEqual(
            SessionCSV.text(from: records),
            "Ended at,Time zone,Type,Minutes,Task,Note,Interruptions\r\n2026-12-25T09:00:00+09:00,Asia/Seoul,Focus,25,Write report,,\r\n"
        )
    }
}
