import XCTest
@testable import PomodoroCore

@MainActor
final class AddAgainTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "AddAgainTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testANewTaskKeepsThePlanAndLeavesTheOldOneDone() throws {
        let today = DueDay(year: 2026, month: 12, day: 30)
        let old = try XCTUnwrap(tracker.addTask(titled: "Pay rent #home /2 /50m @fri", today: today))
        tracker.setNote("Ask Mina", for: old.id)
        tracker.toggleDone(old.id)
        let new = try XCTUnwrap(tracker.addAgain(old.id))
        XCTAssertNotEqual(new.id, old.id)
        XCTAssertEqual([new.title, new.progressText], ["Pay rent #home", "0/2"])
        XCTAssertEqual(new.focusMinutes, 50)
        XCTAssertEqual(new.note, "Ask Mina")
        XCTAssertNil(new.dueDay)
        XCTAssertFalse(new.isDone)
        XCTAssertEqual(tracker.doneTasks.map(\.id), [old.id])
        XCTAssertEqual(tracker.activeTask?.id, new.id)
        XCTAssertEqual(try store.load().tasks.map(\.id), [old.id, new.id])
    }

    func testItCanBeTakenBack() throws {
        let old = try XCTUnwrap(tracker.addTask(titled: "Pay rent"))
        tracker.toggleDone(old.id)
        let before = tracker.data
        tracker.addAgain(old.id)
        XCTAssertEqual(tracker.addedTasks.count, 1)
        tracker.takeBackAddedTasks()
        XCTAssertEqual(tracker.data.tasks, before.tasks)
        XCTAssertNil(tracker.data.activeTaskID)
    }

    func testOnlyFinishedTasksThatDoNotRepeat() throws {
        let open = try XCTUnwrap(tracker.addTask(titled: "Read book"))
        XCTAssertNil(tracker.addAgain(open.id))
        tracker.setRepetition(.everyDay, for: open.id)
        tracker.toggleDone(open.id)
        XCTAssertNil(tracker.addAgain(open.id))
        XCTAssertNil(tracker.addAgain(UUID()))
        XCTAssertEqual(tracker.data.tasks.count, 1)
    }
}
