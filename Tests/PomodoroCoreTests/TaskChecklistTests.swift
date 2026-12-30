import XCTest
@testable import PomodoroCore

final class TaskChecklistTests: XCTestCase {
    private let today = DueDay(year: 2026, month: 12, day: 30)
    private let noon = Date(timeIntervalSince1970: 1_798_632_000)

    private func checklist(open: [TaskItem], done: [TaskItem] = []) -> TaskChecklist? {
        TaskChecklist(open: open, done: done, today: today, timeZone: .gmt, locale: Locale(identifier: "en_US"))
    }

    func testOpenTasksComeAfterTheTasksDoneToday() throws {
        let list = try XCTUnwrap(checklist(
            open: [
                TaskItem(title: "Write report", completedFocuses: 1, estimatedFocuses: 3, dueDay: today.adding(days: 1)),
                TaskItem(title: "Read book", completedFocuses: 2),
                TaskItem(title: "Pay rent", dueDay: today)
            ],
            done: [
                TaskItem(title: "Call bank", isDone: true, estimatedFocuses: 1, doneAt: noon),
                TaskItem(title: "Buy milk", isDone: true, doneAt: noon - 86_400),
                TaskItem(title: "Old", isDone: true)
            ]
        ))
        XCTAssertEqual(list.count, 4)
        XCTAssertEqual(list.text, """
            - [x] Call bank
            - [ ] Write report (1/3, Due tomorrow)
            - [ ] Read book
            - [ ] Pay rent (Due today)
            """)
    }

    func testStepsAreCopiedUnderTheirTaskAndComeBackWhenPasted() throws {
        var task = TaskItem(title: "Move")
        task.note = "Moving day\n- Pack books\n- [x] Call Mina"
        let list = try XCTUnwrap(checklist(open: [task, TaskItem(title: "Read book")]))
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(list.text, """
            - [ ] Move
              - [ ] Pack books
              - [x] Call Mina
            - [ ] Read book
            """)
        XCTAssertEqual(TaskLines.tasks(in: list.text), [
            TaskLines.Line(title: "Move", note: "- [ ] Pack books\n- [x] Call Mina"), TaskLines.Line(title: "Read book")
        ])
    }

    func testNothingIsCopiedWithoutTasks() {
        XCTAssertNil(checklist(open: [], done: [TaskItem(title: "Old", isDone: true)]))
    }
}
