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

        tracker.restoreRemovedTask()
        XCTAssertEqual(tracker.data, before)
        XCTAssertEqual(try store.load(), before)
        XCTAssertNil(tracker.removedTask)
    }

    func testUndoDuringAFocusStillCountsThatFocusForTheTask() throws {
        let ids = try add("Write report")
        tracker.beginFocus()
        tracker.removeTask(ids[0])
        tracker.restoreRemovedTask()
        finishFocus()
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1])
    }

    func testUndoLeavesATaskChosenMeanwhileSelected() throws {
        let ids = try add("Write report", "Read book")
        tracker.removeTask(ids[0])
        tracker.selectTask(ids[1])
        tracker.restoreRemovedTask()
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
        tracker.restoreRemovedTask()
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1])
        tracker.restoreRemovedSession()
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [2])
    }

    func testOnlyTheLastTaskCanBeBroughtBack() throws {
        let ids = try add("Write report", "Read book")
        tracker.removeTask(ids[0])
        tracker.removeTask(ids[1])
        tracker.removeTask(UUID())
        tracker.restoreRemovedTask()
        tracker.restoreRemovedTask()
        XCTAssertEqual(tracker.data.tasks.map(\.id), [ids[1]])
    }

    func testTheOfferEndsWithTheNextFocusARestoreOrDismissal() throws {
        let ids = try add("Write report", "Read book", "Call bank")
        tracker.removeTask(ids[0])
        tracker.beginFocus()
        XCTAssertNil(tracker.removedTask)

        tracker.removeTask(ids[1])
        tracker.forgetRemovedTask()
        XCTAssertNil(tracker.removedTask)

        tracker.removeTask(ids[2])
        tracker.replaceData(with: TrackerData(), keepsFocusTask: false)
        XCTAssertNil(tracker.removedTask)
        tracker.restoreRemovedTask()
        XCTAssertEqual(tracker.data.tasks, [])
    }
}
