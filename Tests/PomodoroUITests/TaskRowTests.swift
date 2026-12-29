import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class TaskRowTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "TaskRowTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
    private let today = DueDay(year: 2026, month: 5, day: 9)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func row(_ task: TaskItem, isActive: Bool = true, today: DueDay? = nil, number: Int? = 1, canStart: Bool = true) -> TaskRow {
        TaskRow(
            task: task,
            isActive: isActive,
            tracker: tracker,
            today: today ?? self.today,
            number: number,
            startFocus: canStart ? { [tracker] in tracker.selectTask(task.id) } : nil,
            copyList: {},
            editNote: {}
        )
    }

    func testARowThatShowsTheSameIsNotDrawnAgain() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        XCTAssertTrue(row(task) == row(task))
    }

    func testARowIsDrawnAgainWhenAnythingItShowsChanges() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        tracker.setFocusMinutes(50, for: task.id)
        let changed = try XCTUnwrap(tracker.data.tasks.first)
        XCTAssertFalse(row(task) == row(changed))
        XCTAssertFalse(row(task) == row(task, isActive: false))
        XCTAssertFalse(row(task) == row(task, today: today.adding(days: 1)))
        XCTAssertFalse(row(task) == row(task, number: 2))
        XCTAssertFalse(row(task) == row(task, canStart: false))
    }
}
