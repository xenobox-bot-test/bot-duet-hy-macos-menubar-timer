@testable import PomodoroCore
import XCTest

@MainActor
final class UndoLastChangeTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "UndoLastChangeTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private let today = DueDay(year: 2026, month: 12, day: 30)
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var titles: [String] { tracker.data.tasks.map(\.title) }

    func testNothingToUndoChangesNothing() {
        tracker.addTask(titled: "Write report")
        tracker.undoLastChange()
        XCTAssertEqual(titles, ["Write report"])
    }

    func testDeletedAndPastedTasksAreTakenBackOnce() throws {
        tracker.addTasks(titled: ["Write report", "Read book"])
        let id = try XCTUnwrap(tracker.data.tasks.first).id
        tracker.removeTask(id)
        tracker.undoLastChange()
        XCTAssertEqual(titles, ["Write report", "Read book"])
        XCTAssertEqual(tracker.data.activeTaskID, id)
        tracker.undoLastChange()
        XCTAssertEqual(titles, ["Write report", "Read book"])
        tracker.addTasks(titled: ["Buy milk", "Call bank"])
        tracker.undoLastChange()
        XCTAssertEqual(titles, ["Write report", "Read book"])
        tracker.undoLastChange()
        XCTAssertEqual(titles, ["Write report", "Read book"])
        XCTAssertTrue(tracker.removedTasks.isEmpty)
    }

    func testTheNewestChangeIsUndoneFirst() throws {
        tracker.addTask(titled: "Write report")
        tracker.addTask(titled: "Read book @fri", today: today)
        let report = try XCTUnwrap(tracker.data.tasks.first).id
        tracker.toggleDone(report, at: now)
        tracker.undoLastChange()
        XCTAssertEqual(tracker.data.tasks.map(\.isDone), [false, false])
        tracker.sortByDueDay()
        tracker.toggleDone(report, at: now)
        XCTAssertEqual(titles, ["Read book", "Write report"])
        tracker.undoLastChange()
        XCTAssertEqual(tracker.data.tasks.map(\.isDone), [false, false])
        XCTAssertEqual(titles, ["Read book", "Write report"])
        tracker.undoLastChange()
        XCTAssertEqual(titles, ["Write report", "Read book"])
    }

    func testMovedDueDatesAndDismissedNotices() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Pay rent")).id
        let yesterday = today.adding(days: -1)
        tracker.setDueDay(yesterday, for: id)
        tracker.moveOverdueTasks(to: today)
        tracker.undoLastChange()
        XCTAssertEqual(tracker.data.tasks.first?.dueDay, yesterday)
        tracker.moveOverdueTasks(to: today)
        tracker.forgetDueMove()
        tracker.undoLastChange()
        XCTAssertEqual(tracker.data.tasks.first?.dueDay, today)
    }

    func testSessionsAreBroughtBackAndTakenOut() throws {
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: now))
        tracker.removeSession(at: 0)
        XCTAssertTrue(tracker.data.sessions.isEmpty)
        tracker.undoLastChange()
        XCTAssertEqual(tracker.data.sessions.count, 1)
        XCTAssertTrue(tracker.addMissedSession(SessionEntry(taskID: nil, endedAt: now - 7200, minutes: 30), at: now))
        XCTAssertEqual(tracker.data.sessions.count, 2)
        tracker.undoLastChange()
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [1500])
    }

    func testStartingFocusForgetsTaskChanges() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.removeTask(id)
        tracker.beginFocus()
        tracker.undoLastChange()
        XCTAssertEqual(titles, [])
    }
}
