import XCTest
@testable import PomodoroCore

final class TaskTagTests: XCTestCase {
    private let day = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let tasks = ["Budget #Work", "Read book #read", "Mail #work", "Walk"].map { TaskItem(title: $0) }

    private func session(_ taskID: UUID?, minutes: Double = 25) -> SessionRecord {
        SessionRecord(phase: .focus, duration: minutes * 60, endedAt: day, taskID: taskID)
    }

    private var data: TrackerData {
        TrackerData(tasks: tasks, sessions: [
            session(tasks[0].id), session(tasks[2].id), session(tasks[1].id, minutes: 30),
            session(tasks[3].id, minutes: 5), session(nil, minutes: 5), session(UUID(), minutes: 5)
        ])
    }

    func testFindsTheFirstTagInATitle() {
        let names = [
            "Write report #work": "work", "#회의 준비하기": "회의", "Plan #2027-goals now": "2027-goals",
            "Two #first #second": "first", "Ends with a dot #work.": "work"
        ]
        for (title, name) in names { XCTAssertEqual(TaskTag(in: title)?.name, name, title) }
        for title in ["Write report", "Fix #42", "C# lesson", "Open a.com/#top", "# heading", ""] {
            XCTAssertNil(TaskTag(in: title), title)
        }
    }

    func testKnowsWhereTheTagIsInATitle() throws {
        for (title, part) in ["Write #work now": "#work", "#회의 준비하기": "#회의", "Fix #42 #home.": "#home", "a#b #c": "#c"] {
            let tag = try XCTUnwrap(TaskTag(in: title))
            XCTAssertEqual(tag.range(in: title).map { String(title[$0]) }, part, title)
            XCTAssertNil(tag.range(in: "Another #one"))
        }
    }

    func testAddsUpFocusForEachTag() {
        let items = TaskFocus.breakdown(of: data, days: 1, endingAt: day, byTag: true)
        XCTAssertEqual(items.map { $0.name() }, ["#Work", "#read", "No tag"])
        XCTAssertEqual(items.map { $0.summary() }, ["2 sessions, 50 min", "1 session, 30 min", "3 sessions, 15 min"])
        XCTAssertEqual(items.reduce(0) { $0 + $1.focusTime }, data.sessions.reduce(0) { $0 + $1.duration })
    }

    func testATagOpensTheSessionsItCounted() {
        let items = TaskFocus.breakdown(of: data, days: 1, endingAt: day, byTag: true)
        for item in items { XCTAssertEqual(TaskSessions(of: item.id, in: data).focus, item) }
        XCTAssertEqual(TaskSessions(of: .tag("work"), in: data).indices, [0, 1])
        XCTAssertEqual(TaskSessions(of: .noTag, in: data).indices, [3, 4, 5])
    }

    func testGroupsTasksByTagWithTheBiggestFirst() {
        let titles = ["Write #work", "Walk", "Read #book", "Mail #Work", "Paint #art", "Plan #work later"]
        let groups = TaskTag.groups(of: titles.map { TaskItem(title: $0) })
        XCTAssertEqual(groups.map(\.id), ["work", "art", "book"])
        XCTAssertEqual(groups.map(\.tag.name), ["work", "art", "book"])
        XCTAssertEqual(groups[0].tasks.map(\.title), ["Write #work", "Mail #Work", "Plan #work later"])
        XCTAssertEqual(TaskTag.groups(of: [TaskItem(title: "Walk")]), [])
    }

    func testTagsAreOfferedOnlyWhenATaskHasOne() {
        XCTAssertTrue(TaskTag.isUsed(in: tasks))
        XCTAssertFalse(TaskTag.isUsed(in: [TaskItem(title: "Walk")]))
    }
}
