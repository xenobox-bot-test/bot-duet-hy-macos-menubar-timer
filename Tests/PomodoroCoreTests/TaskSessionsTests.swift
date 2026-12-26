import XCTest
@testable import PomodoroCore

final class TaskSessionsTests: XCTestCase {
    private let report = TaskItem(title: "Write report")
    private let review = TaskItem(title: "Review code")
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func session(_ taskID: UUID?, _ phase: SessionPhase = .focus, minutes: Double = 25) -> SessionRecord {
        SessionRecord(phase: phase, duration: minutes * 60, endedAt: start, taskID: taskID)
    }

    private lazy var data = TrackerData(tasks: [report, review], sessions: [
        session(report.id),
        session(nil),
        session(review.id),
        session(UUID()),
        session(nil, .shortBreak, minutes: 5),
        session(report.id, minutes: 50),
        session(UUID(), minutes: 10)
    ])

    func testATaskHasOnlyItsOwnSessions() {
        let sessions = TaskSessions(of: .task(report.id), in: data)
        XCTAssertEqual(sessions.indices, [0, 5])
        XCTAssertEqual(sessions.focus.name(), "Write report")
        XCTAssertEqual(sessions.focus.summary(), "2 sessions, 1 h 15 min")
    }

    func testFocusWithoutATaskLeavesBreaksOut() {
        let sessions = TaskSessions(of: .noTask, in: data)
        XCTAssertEqual(sessions.indices, [1])
        XCTAssertEqual(sessions.focus.name(), "No task")
    }

    func testDeletedTasksAreTakenTogether() {
        let sessions = TaskSessions(of: .deletedTasks, in: data)
        XCTAssertEqual(sessions.indices, [3, 6])
        XCTAssertEqual(sessions.focus.summary(), "2 sessions, 35 min")
    }

    func testATaskDeletedLaterKeepsItsSessions() {
        data.tasks.removeFirst()
        let sessions = TaskSessions(of: .task(report.id), in: data)
        XCTAssertEqual(sessions.indices, [0, 5])
        XCTAssertEqual(sessions.focus.name(), "Deleted task")
    }

    func testMatchesTheTotalsByTask() {
        let items = TaskFocus.breakdown(of: data, days: 1, endingAt: start)
        XCTAssertEqual(items.count, 4)
        for item in items {
            XCTAssertEqual(TaskSessions(of: item.id, in: data).focus, item)
        }
    }
}
