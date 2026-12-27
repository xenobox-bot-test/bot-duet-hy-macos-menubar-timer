import XCTest
@testable import PomodoroCore

final class TaskFocusTests: XCTestCase {
    private let report = TaskItem(title: "Write report")
    private let review = TaskItem(title: "Review code")

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func focus(_ taskID: UUID?, _ endedAt: Date, minutes: Double = 25, zone: String? = nil, note: String? = nil) -> SessionRecord {
        SessionRecord(
            phase: .focus,
            duration: minutes * 60,
            endedAt: endedAt,
            taskID: taskID,
            timeZoneIdentifier: zone,
            note: note
        )
    }

    private func breakdown(_ sessions: [SessionRecord], days: Int = 1, at now: Date? = nil) -> [TaskFocus] {
        TaskFocus.breakdown(
            of: TrackerData(tasks: [report, review], sessions: sessions),
            days: days,
            endingAt: now ?? date(25, 12),
            calendar: calendar
        )
    }

    func testAddsUpFocusForEachTaskLongestFirst() {
        let items = breakdown([
            focus(report.id, date(25, 9)),
            focus(review.id, date(25, 10)),
            focus(review.id, date(25, 11), minutes: 50)
        ])
        XCTAssertEqual(items.map { $0.name() }, ["Review code", "Write report"])
        XCTAssertEqual(items.map { $0.summary() }, ["2 sessions, 1 h 15 min", "1 session, 25 min"])
    }

    func testPercentagesAddUpToOneHundred() {
        let thirds = breakdown([focus(report.id, date(25, 9)), focus(review.id, date(25, 10)), focus(nil, date(25, 11))])
        XCTAssertEqual(TaskFocus.percentages(of: thirds), [34, 33, 33])
        let uneven = breakdown([
            focus(report.id, date(25, 9), minutes: 200),
            focus(review.id, date(25, 11), minutes: 0.5)
        ])
        XCTAssertEqual(TaskFocus.percentages(of: uneven), [100, 0])
        XCTAssertEqual(TaskFocus.percentages(of: []), [])
        XCTAssertEqual(TaskFocus.percentages(of: breakdown([focus(nil, date(25, 9), minutes: 0)])), [0])
    }

    func testTextListsTheTotalAndEachTask() {
        let items = breakdown([
            focus(report.id, date(25, 9)),
            focus(review.id, date(25, 10)),
            focus(review.id, date(25, 11), minutes: 50),
            focus(nil, date(25, 12), minutes: 5)
        ])
        XCTAssertEqual(TaskFocus.text(of: items, dates: "Fri, Dec 25, 2026"), """
            Fri, Dec 25, 2026: 4 sessions, 1 h 45 min
            - Review code: 2 sessions, 1 h 15 min
            - Write report: 1 session, 25 min
            - No task: 1 session, 5 min
            """)
    }

    func testTextListsEachNoteOnceUnderItsTask() {
        let sessions = [
            focus(report.id, date(24, 9), note: "Outline"),
            focus(report.id, date(25, 9), note: "First draft"),
            focus(report.id, date(25, 10), note: "Second draft"),
            focus(report.id, date(25, 11), note: "First draft"),
            focus(review.id, date(25, 12))
        ]
        XCTAssertEqual(breakdown(sessions).map(\.notes), [["First draft", "Second draft"], []])
        XCTAssertEqual(TaskFocus.text(of: breakdown(sessions), dates: "Fri, Dec 25, 2026"), """
            Fri, Dec 25, 2026: 4 sessions, 1 h 40 min
            - Write report: 3 sessions, 1 h 15 min
              - First draft
              - Second draft
            - Review code: 1 session, 25 min
            """)
        XCTAssertEqual(breakdown(sessions, days: 2).first?.notes, ["Outline", "First draft", "Second draft"])
    }

    func testEqualTimesKeepTheTaskListOrder() {
        let items = breakdown([
            focus(nil, date(25, 9)), focus(review.id, date(25, 10)), focus(report.id, date(25, 11))
        ])
        XCTAssertEqual(items.map(\.id), [.task(report.id), .task(review.id), .noTask])
    }

    func testFocusWithoutATaskAndForDeletedTasksIsKept() {
        let items = breakdown([
            focus(nil, date(25, 8)),
            focus(UUID(), date(25, 9)),
            focus(UUID(), date(25, 10))
        ])
        XCTAssertEqual(items.map(\.id), [.deletedTasks, .noTask])
        XCTAssertEqual(items.map { $0.name() }, ["Deleted tasks", "No task"])
        XCTAssertEqual(items.map(\.focusCount), [2, 1])
    }

    func testBreaksAreLeftOut() {
        let sessions = [SessionPhase.shortBreak, .longBreak].map {
            SessionRecord(phase: $0, duration: 300, endedAt: date(25, 9))
        }
        XCTAssertEqual(breakdown(sessions), [])
    }

    func testLastSevenDaysStartAtMidnightSixDaysAgo() {
        let sessions = [
            focus(report.id, date(18, 23, 59)),
            focus(report.id, date(19, 0)),
            focus(report.id, date(24, 23, 59)),
            focus(report.id, date(25, 0))
        ]
        XCTAssertEqual(breakdown(sessions, days: 7).map(\.focusCount), [3])
        XCTAssertEqual(breakdown(sessions).map(\.focusCount), [1])
    }

    func testSessionsFromAnotherTimeZoneCountOnTheirOwnDay() {
        let sessions = [
            focus(report.id, date(25, 9), zone: "America/New_York"),
            focus(review.id, date(25, 9), zone: "Asia/Seoul")
        ]
        XCTAssertEqual(breakdown(sessions).map(\.id), [.task(review.id)])
        XCTAssertEqual(breakdown(sessions, at: date(24, 12)).map(\.id), [.task(report.id)])
        XCTAssertEqual(breakdown(sessions, days: 7).map(\.focusCount), [1, 1])
    }

    func testTotalsMatchTheDailyStatistics() {
        let sessions = (18...25).flatMap { day in
            [focus(report.id, date(day, 0)), focus(nil, date(day, 23, 59)), focus(UUID(), date(day, 13), minutes: 40)]
        }
        let now = date(25, 23, 59)
        let days = DailyStatistics.recentDays(7, endingAt: now, sessions: sessions, calendar: calendar)
        let items = breakdown(sessions, days: 7, at: now)
        XCTAssertEqual(items.map(\.focusCount).reduce(0, +), days.map(\.focusCount).reduce(0, +))
        XCTAssertEqual(items.map(\.focusTime).reduce(0, +), days.map(\.focusTime).reduce(0, +))
    }
}
