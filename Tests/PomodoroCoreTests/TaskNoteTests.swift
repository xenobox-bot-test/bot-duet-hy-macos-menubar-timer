import XCTest
@testable import PomodoroCore

@MainActor
final class TaskNoteTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "TaskNoteTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testTheNoteIsTrimmedAndSaved() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Pay rent")).id
        tracker.setNote("  Ask Mina\nabout the deposit \n", for: id)
        XCTAssertEqual(tracker.activeTask?.note, "Ask Mina\nabout the deposit")
        XCTAssertEqual(try store.load().tasks.first?.note, "Ask Mina\nabout the deposit")
        tracker.setNote("Lost", for: UUID())
        XCTAssertEqual(tracker.data.tasks.map(\.note), ["Ask Mina\nabout the deposit"])
    }

    func testAnEmptyNoteIsRemoved() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Pay rent")).id
        tracker.setNote("Ask Mina", for: id)
        tracker.setNote(" \n ", for: id)
        XCTAssertNil(tracker.activeTask?.note)
        XCTAssertNil(try store.load().tasks.first?.note)
    }

    func testLinesWithADashAreSteps() {
        let note = TaskNote("Moving day\n- Pack books\n  - [x] Call Mina\n- [ ] Return keys\n-5 degrees\n- \n- [x]")
        XCTAssertEqual(note.text, "Moving day\n-5 degrees\n- \n- [x]")
        XCTAssertEqual(note.steps.map(\.title), ["Pack books", "Call Mina", "Return keys"])
        XCTAssertEqual(note.steps.map(\.isDone), [false, true, false])
        XCTAssertEqual(note.progress(), "1 of 3 steps done")
        XCTAssertNil(TaskNote("Ask Mina - today").progress())
        XCTAssertNil(TaskNote("- Pack books").text)
        XCTAssertEqual(TaskNote("- Pack books\r\n- Call Mina").steps.map(\.title), ["Pack books", "Call Mina"])
    }

    func testAStepIsTickedAndSavedAlone() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Move")).id
        tracker.setNote("Moving day\n- Pack books\n- Call Mina", for: id)
        tracker.toggleStep(2, for: id)
        XCTAssertEqual(tracker.activeTask?.note, "Moving day\n- Pack books\n- [x] Call Mina")
        XCTAssertEqual(try store.load().tasks.first?.note, "Moving day\n- Pack books\n- [x] Call Mina")
        tracker.toggleStep(0, for: id)
        tracker.toggleStep(9, for: id)
        tracker.toggleStep(1, for: UUID())
        XCTAssertEqual(tracker.activeTask?.note, "Moving day\n- Pack books\n- [x] Call Mina")
        tracker.toggleStep(2, for: id)
        XCTAssertEqual(tracker.activeTask?.note, "Moving day\n- Pack books\n- [ ] Call Mina")
    }

    func testStepsAreAddedAfterTheLastStep() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Move")).id
        tracker.addSteps("  ", to: id)
        XCTAssertNil(tracker.activeTask?.note)
        tracker.addSteps(" Pack books ", to: id)
        XCTAssertEqual(try store.load().tasks.first?.note, "- [ ] Pack books")
        tracker.setNote("Moving day\n- [x] Pack books\nRing twice", for: id)
        tracker.addSteps("- Call Mina", to: id)
        XCTAssertEqual(tracker.activeTask?.note, "Moving day\n- [x] Pack books\n- [ ] Call Mina\nRing twice")
        tracker.addSteps("Lost", to: UUID())
        tracker.setNote("Ring twice", for: id)
        tracker.addSteps("Return keys\n  - [x] Clean\nWave", to: id)
        XCTAssertEqual(tracker.activeTask?.note, "Ring twice\n- [ ] Return keys\n- [x] Clean\n- [ ] Wave")
    }

    func testStepsStartOverWithTheTask() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Close the shop")).id
        tracker.setNote("- [x] Lights\n- Door", for: id)
        tracker.toggleDone(id)
        let again = try XCTUnwrap(tracker.addAgain(id))
        XCTAssertEqual(again.note, "- [ ] Lights\n- Door")
        XCTAssertEqual(tracker.data.tasks.first?.note, "- [x] Lights\n- Door")
        let daily = try XCTUnwrap(tracker.addTask(titled: "Stretch")).id
        tracker.setNote("- [x] Neck", for: daily)
        tracker.setRepetition(.everyDay, for: daily)
        tracker.toggleDone(daily)
        tracker.reopenDailyTasks(at: Date())
        XCTAssertEqual(tracker.data.tasks.last?.note, "- [x] Neck")
        tracker.reopenDailyTasks(at: Date() + 2 * 24 * 3600)
        XCTAssertEqual(tracker.data.tasks.last?.note, "- [ ] Neck")
    }

    func testOldFilesWithoutNotesStillOpen() throws {
        let old = Data(#"{"id":"11111111-1111-1111-1111-111111111111","title":"Pay rent","isDone":false,"completedFocuses":2}"#.utf8)
        let task = try JSONDecoder().decode(TaskItem.self, from: old)
        XCTAssertNil(task.note)
        XCTAssertEqual(task.completedFocuses, 2)
    }
}
