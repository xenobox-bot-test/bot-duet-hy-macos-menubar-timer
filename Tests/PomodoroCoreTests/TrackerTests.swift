import XCTest
@testable import PomodoroCore

@MainActor
final class TrackerTests: XCTestCase {
    private let endedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func makeStore() -> TrackerStore {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    }

    private func focus(duration: TimeInterval = 1500) -> PomodoroTimer.Completion {
        PomodoroTimer.Completion(phase: .focus, duration: duration, endedAt: endedAt)
    }

    func testMissingFileStartsEmpty() throws {
        XCTAssertEqual(try makeStore().load(), TrackerData())
    }

    func testAddTaskTrimsTitleAndRejectsBlank() {
        let tracker = Tracker(store: makeStore())
        XCTAssertNil(tracker.addTask(titled: "  \n"))
        let task = tracker.addTask(titled: "  Write tests ")
        XCTAssertEqual(task?.title, "Write tests")
        XCTAssertEqual(tracker.activeTask, task)
    }

    func testFocusIsCreditedToActiveTask() throws {
        let tracker = Tracker(store: makeStore())
        let first = try XCTUnwrap(tracker.addTask(titled: "First"))
        let second = try XCTUnwrap(tracker.addTask(titled: "Second"))
        tracker.selectTask(second.id)
        tracker.record(focus())
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [0, 1])
        XCTAssertEqual(tracker.data.sessions.first?.taskID, second.id)
        XCTAssertNotEqual(tracker.data.sessions.first?.taskID, first.id)
    }

    func testSessionRemembersTheTimeZoneItEndedIn() {
        let store = makeStore()
        var zone = TimeZone(identifier: "Asia/Seoul")!
        let tracker = Tracker(store: store, timeZone: { zone })
        tracker.record(focus())
        zone = TimeZone(identifier: "America/New_York")!
        tracker.record(focus())
        XCTAssertEqual(
            Tracker(store: store).data.sessions.map(\.timeZoneIdentifier),
            ["Asia/Seoul", "America/New_York"]
        )
    }

    func testBreakIsNotCreditedToTask() {
        let tracker = Tracker(store: makeStore())
        tracker.addTask(titled: "First")
        tracker.record(PomodoroTimer.Completion(phase: .shortBreak, duration: 300, endedAt: endedAt))
        XCTAssertEqual(tracker.data.tasks.first?.completedFocuses, 0)
        XCTAssertNil(tracker.data.sessions.first?.taskID)
    }

    func testFocusWithoutTasksIsStillLogged() {
        let tracker = Tracker(store: makeStore())
        tracker.record(focus())
        XCTAssertEqual(tracker.data.sessions.count, 1)
    }

    func testRenameTrimsKeepsProgressAndRejectsBlank() throws {
        let store = makeStore()
        let tracker = Tracker(store: store)
        let task = try XCTUnwrap(tracker.addTask(titled: "Wriet report"))
        tracker.record(focus())
        XCTAssertTrue(tracker.renameTask(task.id, to: " Write report\n"))
        XCTAssertFalse(tracker.renameTask(task.id, to: "  "))
        XCTAssertFalse(tracker.renameTask(UUID(), to: "Other"))
        let reloaded = Tracker(store: store)
        XCTAssertEqual(reloaded.data.tasks, [
            TaskItem(id: task.id, title: "Write report", completedFocuses: 1)
        ])
        XCTAssertEqual(reloaded.activeTask?.id, task.id)
    }

    func testDataSavedByAnEarlierVersionStillLoads() throws {
        let store = makeStore()
        let id = UUID()
        let json = """
        {"tasks":[{"id":"\(id.uuidString)","title":"Old","isDone":false,"completedFocuses":2}],
        "activeTaskID":"\(id.uuidString)",
        "sessions":[{"phase":"focus","duration":1500,"endedAt":800000000}]}
        """
        try FileManager.default.createDirectory(
            at: store.fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(json.utf8).write(to: store.fileURL)
        let tracker = Tracker(store: store)
        XCTAssertNil(tracker.storageError)
        XCTAssertEqual(tracker.activeTask?.completedFocuses, 2)
        XCTAssertEqual(tracker.data.sessions.count, 1)
    }

    func testDoneAndRemovedTasksStopBeingActive() throws {
        let tracker = Tracker(store: makeStore())
        let first = try XCTUnwrap(tracker.addTask(titled: "First"))
        tracker.toggleDone(first.id)
        XCTAssertNil(tracker.activeTask)
        tracker.selectTask(first.id)
        XCTAssertNil(tracker.activeTask)
        let second = try XCTUnwrap(tracker.addTask(titled: "Second"))
        XCTAssertEqual(tracker.activeTask?.id, second.id)
        tracker.removeTask(second.id)
        XCTAssertNil(tracker.activeTask)
        XCTAssertEqual(tracker.data.tasks.map(\.id), [first.id])
    }

    func testStateSurvivesRelaunch() {
        let store = makeStore()
        let tracker = Tracker(store: store)
        tracker.addTask(titled: "Persist me")
        tracker.record(focus())
        XCTAssertNil(tracker.storageError)
        XCTAssertEqual(Tracker(store: store).data, tracker.data)
    }

    func testUnreadableFileIsKeptAsideAndReported() throws {
        let store = makeStore()
        let folder = store.fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let broken = Data("not json".utf8)
        try broken.write(to: store.fileURL)
        let tracker = Tracker(store: store)
        XCTAssertEqual(tracker.data, TrackerData())
        XCTAssertNotNil(tracker.storageError)
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        XCTAssertEqual(files.count, 1)
        XCTAssertEqual(try Data(contentsOf: XCTUnwrap(files.first)), broken)
    }

    func testControllerCompletionReachesTracker() {
        var date = endedAt
        let tracker = Tracker(store: makeStore())
        let controller = TimerController(timeSource: TimeSource(
            date: { date },
            uptime: { date.timeIntervalSinceReferenceDate }
        ))
        controller.onCompletion = tracker.record
        controller.toggle()
        date += 1500
        controller.refresh()
        XCTAssertEqual(tracker.data.sessions, [
            SessionRecord(
                phase: .focus,
                duration: 1500,
                endedAt: date,
                timeZoneIdentifier: TimeZone.autoupdatingCurrent.identifier
            )
        ])
    }
}
