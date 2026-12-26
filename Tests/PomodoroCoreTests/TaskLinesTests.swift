import XCTest
@testable import PomodoroCore

@MainActor
final class TaskLinesTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testEveryLineIsATaskWithoutItsListMark() {
        let text = "- Write report\r\n  * 메일 쓰기\n\n• Read book\n1. Call bank\n12) Buy milk\n- [ ] Clean desk\n[x] Pay rent\n   \n- "
        XCTAssertEqual(TaskLines.titles(in: text), [
            "Write report", "메일 쓰기", "Read book", "Call bank", "Buy milk", "Clean desk", "Pay rent"
        ])
    }

    func testMarksInsideATitleStay() {
        XCTAssertEqual(TaskLines.titles(in: "-5 degrees\n2026. plan\n3 calls\nRe-read [draft] - part 1. intro"), [
            "-5 degrees", "2026. plan", "3 calls", "Re-read [draft] - part 1. intro"
        ])
        XCTAssertEqual(TaskLines.titles(in: "\n \n"), [])
    }

    func testAddedTasksCanBeTakenBackTogether() throws {
        tracker.addTasks(titled: ["Write report", " ", "Read book"])
        XCTAssertEqual(tracker.activeTask?.title, "Write report")
        XCTAssertEqual(tracker.addedTasks.count, 2)
        tracker.addTasks(titled: ["Call bank"])
        let active = tracker.data.activeTaskID
        tracker.takeBackAddedTasks()
        XCTAssertEqual(try store.load().tasks.map(\.title), ["Write report", "Read book"])
        XCTAssertEqual(tracker.data.activeTaskID, active)
        XCTAssertEqual(tracker.removedTasks, [])
        tracker.takeBackAddedTasks()
        XCTAssertEqual(tracker.data.tasks.count, 2)
    }

    func testTheOfferEndsWithADeletionOrTheNextFocus() throws {
        tracker.addTasks(titled: ["Write report", "Read book"])
        let first = try XCTUnwrap(tracker.data.tasks.first)
        tracker.removeTask(first.id)
        XCTAssertEqual(tracker.addedTasks, [])
        XCTAssertEqual(tracker.removedTasks.map(\.task.id), [first.id])
        tracker.addTasks(titled: ["Call bank"])
        XCTAssertEqual(tracker.removedTasks, [])
        tracker.beginFocus()
        XCTAssertEqual(tracker.addedTasks, [])
        tracker.addTasks(titled: [" "])
        XCTAssertEqual(tracker.addedTasks, [])
    }
}
