import XCTest
@testable import PomodoroCore

@MainActor
final class TaskEstimateTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func finishFocus() {
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: Date()))
    }

    func testTaskWithoutAnEstimateShowsOnlyWhatIsDone() throws {
        tracker.addTask(titled: "Write report")
        finishFocus()
        let task = try XCTUnwrap(tracker.activeTask)
        XCTAssertNil(task.estimatedFocuses)
        XCTAssertEqual(task.progressText, "1")
        XCTAssertFalse(task.isPastEstimate)
    }

    func testProgressCountsUpToAndPastTheEstimate() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.setEstimate(2, for: id)
        var shown: [String] = []
        var past: [Bool] = []
        for _ in 0..<3 {
            finishFocus()
            let task = try XCTUnwrap(tracker.activeTask)
            shown.append(task.progressText)
            past.append(task.isPastEstimate)
        }
        XCTAssertEqual(shown, ["1/2", "2/2", "3/2"])
        XCTAssertEqual(past, [false, false, true])
        tracker.removeSession(at: 0)
        XCTAssertEqual(tracker.activeTask?.progressText, "2/2")
    }

    func testEstimateStaysInRangeAndZeroRemovesIt() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.setEstimate(99, for: id)
        XCTAssertEqual(tracker.activeTask?.estimatedFocuses, 24)
        tracker.setEstimate(-1, for: id)
        XCTAssertNil(tracker.activeTask?.estimatedFocuses)
        tracker.setEstimate(3, for: UUID())
        XCTAssertNil(tracker.activeTask?.estimatedFocuses)
    }

    func testEstimateSurvivesRelaunchAndRenaming() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.setEstimate(4, for: id)
        tracker.renameTask(id, to: "Send report")
        XCTAssertEqual(Tracker(store: store).activeTask, TaskItem(id: id, title: "Send report", estimatedFocuses: 4))
    }

    func testFileSavedBeforeEstimatesLoadsWithoutOne() throws {
        let id = UUID()
        let json = """
        {"tasks":[{"id":"\(id.uuidString)","title":"Old","isDone":false,"completedFocuses":3}],
        "activeTaskID":"\(id.uuidString)","sessions":[]}
        """
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(json.utf8).write(to: store.fileURL)
        XCTAssertNil(tracker.unreadableFileCopy)
        XCTAssertEqual(tracker.activeTask, TaskItem(id: id, title: "Old", completedFocuses: 3))
        tracker.setEstimate(5, for: id)
        XCTAssertEqual(Tracker(store: store).activeTask?.progressText, "3/5")
    }
}
