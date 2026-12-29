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

    private func titles(in text: String) -> [String] { TaskLines.tasks(in: text).map(\.title) }

    func testEveryLineIsATaskWithoutItsListMark() {
        let text = "- Write report\r\n* 메일 쓰기\n\n• Read book\n1. Call bank\n12) Buy milk\n- [ ] Clean desk\n[x] Pay rent\n   \n- "
        XCTAssertEqual(titles(in: text), [
            "Write report", "메일 쓰기", "Read book", "Call bank", "Buy milk", "Clean desk", "Pay rent"
        ])
    }

    func testIndentedListLinesAreStepsOfTheTaskAbove() {
        let text = "- [ ] Move /2\n  - [x] Pack books\n\t* 열쇠 돌려주기\n    1. Clean\n- Call Mina\nShopping:\n  - Milk\n  bread"
        XCTAssertEqual(TaskLines.tasks(in: text), [
            TaskLines.Line(title: "Move /2", note: "- [x] Pack books\n- [ ] 열쇠 돌려주기\n- [ ] Clean"),
            TaskLines.Line(title: "Call Mina"),
            TaskLines.Line(title: "Shopping:", note: "- [ ] Milk"),
            TaskLines.Line(title: "bread")
        ])
        XCTAssertEqual(titles(in: "  - Write report\n  - Read book\n- Call bank"), ["Write report", "Read book", "Call bank"])
        XCTAssertEqual(TaskLines.tasks(in: "  - Write report\n  - Read book").compactMap(\.note), [])
    }

    func testTasksAreAddedWithTheirSteps() throws {
        tracker.addTasks(TaskLines.tasks(in: "- Move /2\n  - Pack books\n- Call Mina"))
        let tasks = try store.load().tasks
        XCTAssertEqual(tasks.map(\.title), ["Move", "Call Mina"])
        XCTAssertEqual(tasks.map(\.estimatedFocuses), [2, nil])
        XCTAssertEqual(tasks.map(\.note), ["- [ ] Pack books", nil])
        tracker.takeBackAddedTasks()
        XCTAssertEqual(try store.load().tasks, [])
    }

    func testMarksInsideATitleStay() {
        XCTAssertEqual(titles(in: "-5 degrees\n2026. plan\n3 calls\nRe-read [draft] - part 1. intro"), [
            "-5 degrees", "2026. plan", "3 calls", "Re-read [draft] - part 1. intro"
        ])
        XCTAssertEqual(titles(in: "\n \n"), [])
    }

    func testANumberAfterASlashAtTheEndIsTheEstimate() throws {
        let typed = ["Write report /3", " 메일 쓰기  / 12 ", "Part 1/3", "Read a/b /2 again", "/3", "Plan /0", "Plan /25", "Plan / 3 /4"]
            .map { TypedTask($0) }
        XCTAssertEqual(typed.map { $0?.title }, [
            "Write report", "메일 쓰기", "Part 1/3", "Read a/b /2 again", "/3", "Plan /0", "Plan /25", "Plan / 3"
        ])
        XCTAssertEqual(typed.map { $0?.estimate }, [3, 12, nil, nil, nil, nil, nil, 4])
        XCTAssertNil(TypedTask(" \n "))
        let added = try XCTUnwrap(tracker.addTask(titled: "Write report /3"))
        XCTAssertEqual([added.title, added.progressText], ["Write report", "0/3"])
        tracker.addTasks(titled: ["Read book /1", "Call bank"])
        tracker.renameTask(added.id, to: "Draft /2")
        XCTAssertEqual(try store.load().tasks.map(\.title), ["Draft /2", "Read book", "Call bank"])
        XCTAssertEqual(try store.load().tasks.map(\.estimatedFocuses), [3, 1, nil])
    }

    func testADayAfterAnAtSignAtTheEndIsTheDueDate() throws {
        let wednesday = DueDay(year: 2026, month: 12, day: 30)
        let days: [(String, Int?)] = [
            ("today", 0), ("오늘", 0), ("Tomorrow", 1), ("내일", 1), ("모레", 2), ("thu", 1), ("FRI", 2), ("금요일", 2),
            ("일", 4), ("tuesday", 6), ("wed", 7), ("수", 7), ("tom", nil), ("example.com", nil), ("", nil)
        ]
        for (name, offset) in days {
            let typed = TypedTask("Write report @\(name)", today: wednesday)
            XCTAssertEqual(typed?.dueDay, offset.map(wednesday.adding), name)
            XCTAssertEqual(typed?.title, offset == nil ? "Write report @\(name)" : "Write report", name)
        }
        for text in ["Write report /3 @fri", "Write report @금 /3"] {
            let typed = TypedTask(text, today: wednesday)
            XCTAssertEqual([typed?.title, typed.map { "\($0.estimate ?? 0)" }], ["Write report", "3"], text)
            XCTAssertEqual(typed?.dueDay, wednesday.adding(days: 2), text)
        }
        XCTAssertEqual(TypedTask("@fri", today: wednesday)?.title, "@fri")
        XCTAssertEqual(TypedTask("Meet @fri then @mon", today: wednesday)?.title, "Meet @fri then")
        tracker.addTask(titled: "Write report @tomorrow", today: wednesday)
        tracker.addTasks(titled: ["Read book @fri", "Call bank"], today: wednesday)
        XCTAssertEqual(try store.load().tasks.map(\.dueDay), [wednesday.adding(days: 1), wednesday.adding(days: 2), nil])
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
