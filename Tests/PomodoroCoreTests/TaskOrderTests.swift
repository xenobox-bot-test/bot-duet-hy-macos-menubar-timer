import XCTest
@testable import PomodoroCore

@MainActor
final class TaskOrderTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store)
    private lazy var ids = ["First", "Second", "Third"].compactMap { tracker.addTask(titled: $0)?.id }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var titles: [String] { tracker.data.tasks.map(\.title) }

    func testMovesOneStepAndStopsAtTheEnds() {
        tracker.moveTask(ids[0], by: 1)
        XCTAssertEqual(titles, ["Second", "First", "Third"])
        tracker.moveTask(ids[0], by: 1)
        XCTAssertEqual(titles, ["Second", "Third", "First"])
        XCTAssertFalse(tracker.canMoveTask(ids[0], by: 1))
        tracker.moveTask(ids[0], by: 1)
        XCTAssertEqual(titles, ["Second", "Third", "First"])
        XCTAssertFalse(tracker.canMoveTask(ids[1], by: -1))
        tracker.moveTask(ids[2], by: -1)
        XCTAssertEqual(titles, ["Third", "Second", "First"])
        XCTAssertFalse(tracker.canMoveTask(UUID(), by: 1))
    }

    func testTakesThePlaceOfTheTaskItIsDroppedOn() {
        XCTAssertTrue(tracker.moveTask(ids[0], toPlaceOf: ids[2]))
        XCTAssertEqual(titles, ["Second", "Third", "First"])
        XCTAssertTrue(tracker.moveTask(ids[0], toPlaceOf: ids[1]))
        XCTAssertEqual(titles, ["First", "Second", "Third"])
        XCTAssertFalse(tracker.moveTask(ids[0], toPlaceOf: ids[0]))
        XCTAssertFalse(tracker.moveTask(ids[0], toPlaceOf: UUID()))
        XCTAssertFalse(tracker.moveTask(UUID(), toPlaceOf: ids[0]))
        tracker.toggleDone(ids[1])
        XCTAssertFalse(tracker.moveTask(ids[0], toPlaceOf: ids[1]))
        XCTAssertFalse(tracker.moveTask(ids[1], toPlaceOf: ids[2]))
        XCTAssertTrue(tracker.moveTask(ids[2], toPlaceOf: ids[0]))
        XCTAssertEqual(tracker.openTasks.map(\.title), ["Third", "First"])
    }

    func testOrderSurvivesRelaunch() {
        tracker.moveTask(ids[2], by: -1)
        XCTAssertEqual(Tracker(store: store).data.tasks.map(\.title), ["First", "Third", "Second"])
    }

    func testDoneAndPickedTasksStayTheSameTasks() {
        tracker.toggleDone(ids[0])
        tracker.selectTask(ids[2])
        tracker.moveTask(ids[2], by: -1)
        XCTAssertEqual(titles, ["First", "Third", "Second"])
        let relaunched = Tracker(store: store)
        XCTAssertEqual(relaunched.data.tasks.filter(\.isDone).map(\.title), ["First"])
        XCTAssertEqual(relaunched.activeTask?.title, "Third")
    }

    func testOpenTasksStepOverDoneOnes() {
        tracker.toggleDone(ids[1])
        XCTAssertFalse(tracker.canMoveTask(ids[1], by: 1))
        XCTAssertFalse(tracker.canMoveTask(ids[1], by: -1))
        tracker.moveTask(ids[0], by: 1)
        XCTAssertEqual(tracker.openTasks.map(\.title), ["Third", "First"])
        tracker.moveTask(ids[0], by: -1)
        XCTAssertEqual(tracker.openTasks.map(\.title), ["First", "Third"])
    }

    func testFinishingThePickedTaskPicksTheNextOpenOne() {
        tracker.toggleDone(ids[1])
        XCTAssertEqual(tracker.activeTask?.title, "First")
        tracker.toggleDone(ids[0])
        XCTAssertEqual(tracker.activeTask?.title, "Third")
        tracker.toggleDone(ids[1])
        tracker.toggleDone(ids[2])
        XCTAssertEqual(tracker.activeTask?.title, "Second")
        XCTAssertEqual(Tracker(store: store).activeTask?.title, "Second")
        tracker.toggleDone(ids[1])
        XCTAssertNil(tracker.activeTask)
    }

    func testFinishingATaskWithNothingPickedPicksNothing() {
        tracker.selectTask(ids[0])
        tracker.toggleDone(ids[0])
        XCTAssertNil(tracker.activeTask)
    }

    func testTasksDoneAreCountedOnTheDayTheyWereFinished() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let midnight = Date(timeIntervalSince1970: 1_798_124_400)
        tracker.toggleDone(ids[0], at: midnight - 1)
        tracker.toggleDone(ids[1], at: midnight)
        tracker.toggleDone(ids[2], at: midnight + 60)
        XCTAssertEqual(tracker.tasksDone(on: midnight + 3600, calendar: calendar), 2)
        XCTAssertEqual(tracker.tasksDone(on: midnight - 3600, calendar: calendar), 1)
        XCTAssertEqual(Tracker(store: store).data, tracker.data)
        tracker.toggleDone(ids[2], at: midnight + 120)
        XCTAssertNil(tracker.data.tasks[2].doneAt)
        XCTAssertEqual(tracker.tasksDone(on: midnight + 3600, calendar: calendar), 1)
        tracker.removeDoneTasks()
        XCTAssertEqual(tracker.tasksDone(on: midnight + 3600, calendar: calendar), 0)
    }

    func testATaskGoesToTheTopInOneStep() {
        tracker.selectTask(ids[1])
        tracker.moveTaskToTop(ids[2])
        XCTAssertEqual(tracker.openTasks.map(\.title), ["Third", "First", "Second"])
        XCTAssertEqual(tracker.data.activeTaskID, ids[1])
        XCTAssertEqual(Tracker(store: store).data, tracker.data)
        tracker.moveTaskToTop(ids[2])
        XCTAssertEqual(tracker.openTasks.map(\.title), ["Third", "First", "Second"])
        tracker.toggleDone(ids[2])
        tracker.moveTaskToTop(ids[1])
        XCTAssertEqual(tracker.openTasks.map(\.title), ["Second", "First"])
        XCTAssertEqual(tracker.doneTasks.map(\.title), ["Third"])
        tracker.moveTaskToTop(UUID())
        XCTAssertEqual(tracker.openTasks.map(\.title), ["Second", "First"])
    }

    func testDoneTasksMoveAmongThemselves() {
        tracker.toggleDone(ids[0])
        tracker.toggleDone(ids[2])
        tracker.moveTask(ids[0], by: 1)
        XCTAssertEqual(tracker.doneTasks.map(\.title), ["Third", "First"])
        XCTAssertEqual(tracker.openTasks.map(\.title), ["Second"])
    }

    func testDoneTaskKeepsItsPlaceRecordsAndStatistics() {
        tracker.setEstimate(2, for: ids[1])
        tracker.selectTask(ids[1])
        tracker.beginFocus()
        let end = Date()
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: end))
        let before = tracker.data
        let breakdown = TaskFocus.breakdown(of: before, days: 1, endingAt: end)
        tracker.toggleDone(ids[1])
        XCTAssertEqual(tracker.openTasks.map(\.title), ["First", "Third"])
        XCTAssertEqual(tracker.doneTasks.map(\.progressText), ["1/2"])
        XCTAssertEqual(tracker.data.sessions, before.sessions)
        XCTAssertEqual(TaskFocus.breakdown(of: tracker.data, days: 1, endingAt: end), breakdown)
        XCTAssertEqual(DailyStatistics(sessions: tracker.data.sessions, day: end).focusTime, 1500)
        let relaunched = Tracker(store: store)
        XCTAssertEqual(relaunched.doneTasks.map(\.title), ["Second"])
        relaunched.toggleDone(ids[1])
        XCTAssertEqual(relaunched.data.tasks, before.tasks)
    }

    func testFocusInProgressStaysWithItsTask() {
        tracker.selectTask(ids[1])
        tracker.beginFocus()
        tracker.moveTask(ids[1], by: -1)
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: Date()))
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1, 0, 0])
        XCTAssertEqual(tracker.data.sessions.map(\.taskID), [ids[1]])
    }
}
