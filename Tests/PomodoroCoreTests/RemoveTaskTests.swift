import XCTest
@testable import PomodoroCore

@MainActor
final class RemoveTaskTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store)
    private let start = Date(timeIntervalSince1970: 1_798_156_800)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func finishFocus() {
        tracker.record(PomodoroTimer.Completion(
            phase: .focus,
            duration: 1500,
            endedAt: start.addingTimeInterval(Double(tracker.data.sessions.count) * 3600)
        ))
    }

    private func add(_ titles: String...) throws -> [UUID] {
        try titles.map { try XCTUnwrap(tracker.addTask(titled: $0)).id }
    }

    func testOnlyTasksFinishedBeforeTheDayAreDeleted() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let ids = try add("Old", "Last night", "This morning", "Open", "Repeating")
        let midnight = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-29T00:00:00+09:00"))
        tracker.setRepetition(.everyDay, for: ids[4])
        for (id, hours) in zip(ids, [-50.0, -0.01, 0]) { tracker.toggleDone(id, at: midnight + hours * 3600) }
        tracker.toggleDone(ids[4], at: midnight - 7200)
        let day = DueDay(year: 2026, month: 12, day: 29)
        XCTAssertEqual(tracker.doneTasks(before: day, timeZone: zone).map(\.title), ["Old", "Last night"])
        let before = tracker.data.tasks
        tracker.removeDoneTasks(before: day, timeZone: zone)
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["This morning", "Open", "Repeating"])
        XCTAssertEqual(tracker.removedTasks.count, 2)
        tracker.restoreRemovedTasks()
        XCTAssertEqual(tracker.data.tasks, before)
        tracker.removeDoneTasks(before: DueDay(year: 2026, month: 12, day: 1), timeZone: zone)
        XCTAssertEqual(tracker.data.tasks, before)
    }

    func testAFinishedTaskIsBroughtBackUntilTheNextFocus() throws {
        let ids = try add("Write report", "Read book", "Call bank")
        let before = tracker.data
        tracker.removeTask(ids[2])
        tracker.toggleDone(ids[0], at: start)
        XCTAssertEqual(tracker.finishedTask?.id, ids[0])
        XCTAssertEqual(tracker.data.activeTaskID, ids[1])
        XCTAssertEqual(tracker.removedTasks.map(\.task.id), [ids[2]])
        tracker.undoFinish()
        tracker.undoFinish()
        tracker.restoreRemovedTasks()
        XCTAssertEqual(tracker.data, before)
        XCTAssertEqual(try store.load(), before)

        tracker.toggleDone(ids[0], at: start)
        tracker.selectTask(ids[2])
        tracker.undoFinish()
        XCTAssertEqual(tracker.data.activeTaskID, ids[2])
        tracker.toggleDone(ids[0], at: start)
        tracker.toggleDone(ids[0], at: start)
        XCTAssertNil(tracker.finishedTask)
        tracker.toggleDone(ids[0], at: start)
        tracker.beginFocus()
        tracker.undoFinish()
        XCTAssertNil(tracker.finishedTask)
        XCTAssertEqual(tracker.doneTasks.map(\.id), [ids[0]])
    }

    func testUndoBringsBackTheSameTaskInItsPlaceAndIsSaved() throws {
        let ids = try add("Write report", "Read book", "Call bank")
        tracker.selectTask(ids[1])
        tracker.setEstimate(4, for: ids[1])
        tracker.beginFocus()
        finishFocus()
        let before = tracker.data

        tracker.removeTask(ids[1])
        XCTAssertEqual(try store.load().tasks.map(\.title), ["Write report", "Call bank"])
        XCTAssertNil(tracker.data.activeTaskID)

        tracker.restoreRemovedTasks()
        XCTAssertEqual(tracker.data, before)
        XCTAssertEqual(try store.load(), before)
        XCTAssertEqual(tracker.removedTasks, [])
    }

    func testUndoDuringAFocusStillCountsThatFocusForTheTask() throws {
        let ids = try add("Write report")
        tracker.beginFocus()
        tracker.removeTask(ids[0])
        tracker.restoreRemovedTasks()
        finishFocus()
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1])
    }

    func testUndoLeavesATaskChosenMeanwhileSelected() throws {
        let ids = try add("Write report", "Read book")
        tracker.removeTask(ids[0])
        tracker.selectTask(ids[1])
        tracker.restoreRemovedTasks()
        XCTAssertEqual(tracker.data.activeTaskID, ids[1])
        XCTAssertEqual(tracker.data.focusTaskID, ids[1])
        XCTAssertEqual(tracker.data.tasks.map(\.id), ids)
    }

    func testSessionsChangedWhileTheTaskIsGoneAreCounted() throws {
        let ids = try add("Write report")
        tracker.beginFocus()
        finishFocus()
        finishFocus()
        tracker.removeTask(ids[0])
        tracker.removeSession(at: 0)
        tracker.restoreRemovedTasks()
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1])
        tracker.restoreRemovedSession()
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [2])
    }

    func testOnlyTheLastTaskCanBeBroughtBack() throws {
        let ids = try add("Write report", "Read book")
        tracker.removeTask(ids[0])
        tracker.removeTask(ids[1])
        tracker.removeTask(UUID())
        tracker.restoreRemovedTasks()
        tracker.restoreRemovedTasks()
        XCTAssertEqual(tracker.data.tasks.map(\.id), [ids[1]])
    }

    func testAllDoneTasksGoAndComeBackTogether() throws {
        let ids = try add("Write report", "Read book", "Call bank", "Buy milk")
        for index in [0, 2, 3] {
            if tracker.data.activeTaskID != ids[index] { tracker.selectTask(ids[index]) }
            tracker.beginFocus()
            finishFocus()
            tracker.toggleDone(ids[index])
        }
        XCTAssertEqual(tracker.data.activeTaskID, ids[1])
        let before = tracker.data

        tracker.removeDoneTasks()
        XCTAssertEqual(try store.load().tasks.map(\.id), [ids[1]])
        XCTAssertEqual(tracker.data.activeTaskID, ids[1])
        XCTAssertEqual(tracker.data.sessions, before.sessions)
        tracker.removeSession(at: 1)
        tracker.restoreRemovedTasks()
        XCTAssertEqual(tracker.data.tasks.map(\.id), ids)
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1, 0, 0, 1])
        tracker.restoreRemovedSession()
        XCTAssertEqual(tracker.data, before)
        XCTAssertEqual(try store.load(), before)
    }

    func testNothingHappensWithoutDoneTasks() throws {
        let ids = try add("Write report", "Read book")
        tracker.removeTask(ids[0])
        tracker.removeDoneTasks()
        XCTAssertEqual(tracker.removedTasks.map(\.task.id), [ids[0]])
        XCTAssertEqual(tracker.data.tasks.map(\.id), [ids[1]])
    }

    func testTheOfferEndsWithTheNextFocusARestoreOrDismissal() throws {
        let ids = try add("Write report", "Read book", "Call bank")
        tracker.removeTask(ids[0])
        tracker.beginFocus()
        XCTAssertEqual(tracker.removedTasks, [])

        tracker.removeTask(ids[1])
        tracker.forgetTaskChange()
        XCTAssertEqual(tracker.removedTasks, [])

        tracker.removeTask(ids[2])
        tracker.replaceData(with: TrackerData(), keepsFocusTask: false)
        XCTAssertEqual(tracker.removedTasks, [])
        tracker.restoreRemovedTasks()
        XCTAssertEqual(tracker.data.tasks, [])
    }
}
