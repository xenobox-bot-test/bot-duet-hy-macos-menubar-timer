import XCTest
@testable import PomodoroCore

@MainActor
final class AppModelTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var alerts: [SessionAlert] = []
    private var keepAwake: [Bool] = []
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: suite)
    }

    private lazy var suite = folder.lastPathComponent
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private lazy var timerState = TimerStateStore(defaults: defaults)

    private func launch(_ configuration: TimerConfiguration = .standard) -> AppModel {
        AppModel(
            controller: TimerController(
                configuration: configuration,
                savedTimer: timerState.load(),
                timeSource: TimeSource(
                    date: { [unowned self] in self.date },
                    uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
                )
            ),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            saveTimer: timerState.save,
            postAlert: { [unowned self] in self.alerts.append($0) },
            setKeepAwake: { [unowned self] in self.keepAwake.append($0) }
        )
    }

    private func finishPhase(_ model: AppModel) {
        model.controller.toggle()
        date += model.controller.timer.phaseDuration
        model.controller.refresh()
        model.controller.refresh()
    }

    func testEveryPhaseChangeAlertsOnceWithTheNextStep() {
        let model = launch()
        model.tracker.addTask(titled: "Write report")
        var ends: [Date] = []
        for _ in 0..<8 {
            finishPhase(model)
            ends.append(date)
        }
        let phases: [SessionPhase] = [
            .focus, .shortBreak, .focus, .shortBreak, .focus, .shortBreak, .focus, .longBreak, .focus
        ]
        XCTAssertEqual(alerts, zip(ends, zip(phases, phases.dropFirst())).map { end, step in
            SessionAlert(
                completed: step.0,
                next: step.1,
                taskTitle: "Write report",
                startOffer: StartOffer(phase: step.1, madeAt: end)
            )
        })
    }

    func testTickSavesRecordsThatCouldNotBeSavedEarlier() {
        XCTAssertTrue(FileManager.default.createFile(atPath: folder.path, contents: nil))
        let model = launch()
        model.tracker.addTask(titled: "Write report")
        XCTAssertNotNil(model.tracker.storageError)
        XCTAssertNoThrow(try FileManager.default.removeItem(at: folder))
        model.tick()
        XCTAssertNil(model.tracker.storageError)
        XCTAssertEqual(launch().tracker.data, model.tracker.data)
    }

    func testSkippingDoesNotAlertOrLog() {
        let model = launch()
        model.controller.toggle()
        model.controller.skip()
        XCTAssertTrue(alerts.isEmpty)
        XCTAssertTrue(model.tracker.data.sessions.isEmpty)
    }

    func testFinishedSessionIsLoggedAndSurvivesRelaunch() {
        let model = launch()
        model.tracker.addTask(titled: "Write report")
        finishPhase(model)
        let relaunched = launch()
        XCTAssertEqual(relaunched.tracker.data, model.tracker.data)
        XCTAssertEqual(relaunched.tracker.data.sessions.count, 1)
        XCTAssertEqual(relaunched.tracker.activeTask?.completedFocuses, 1)
    }

    func testTaskFinishedDuringItsFocusStillGetsTheSession() throws {
        let model = launch()
        let task = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        model.controller.toggle()
        date += 1400
        model.tracker.toggleDone(task.id)
        date += 100
        let relaunched = launch()
        XCTAssertEqual(relaunched.tracker.data.tasks.map(\.completedFocuses), [1])
        XCTAssertEqual(relaunched.tracker.data.sessions.map(\.taskID), [task.id])
    }

    func testNextFocusAfterFinishingATaskIsForTheNextOne() throws {
        let model = launch()
        let report = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        let book = try XCTUnwrap(model.tracker.addTask(titled: "Read book"))
        model.controller.toggle()
        date += 1400
        model.tracker.toggleDone(report.id)
        XCTAssertEqual(model.tracker.activeTask?.id, book.id)
        date += 100
        model.tick()
        model.tracker.startFocus(on: book.id, with: model.controller)
        date += 1500
        model.tick()
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [report.id, book.id])
    }

    func testFocusStartedAfterFinishingATaskIsNotCreditedToIt() throws {
        let model = launch()
        let task = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        model.tracker.toggleDone(task.id)
        finishPhase(model)
        XCTAssertEqual(model.tracker.data.tasks.map(\.completedFocuses), [0])
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [nil])
    }

    func testSwitchingOrDeletingTheTaskDuringFocusMovesTheCredit() throws {
        let model = launch()
        let first = try XCTUnwrap(model.tracker.addTask(titled: "First"))
        let second = try XCTUnwrap(model.tracker.addTask(titled: "Second"))
        model.controller.toggle()
        model.tracker.selectTask(second.id)
        date += 1500
        model.controller.refresh()
        XCTAssertEqual(model.tracker.data.tasks.map(\.completedFocuses), [0, 1])
        finishPhase(model)
        model.controller.toggle()
        model.tracker.removeTask(second.id)
        date += 1500
        model.controller.refresh()
        XCTAssertEqual(model.tracker.data.tasks, [first])
        XCTAssertEqual(model.tracker.data.sessions.last?.taskID, nil)
    }

    func testRunningSessionContinuesAfterRelaunch() {
        launch().controller.toggle()
        date += 600
        let model = launch()
        XCTAssertTrue(model.controller.timer.isRunning)
        XCTAssertEqual(model.controller.remainingText, "15:00")
        XCTAssertEqual(keepAwake, [true, true])
        XCTAssertTrue(alerts.isEmpty)
        date += 900
        model.controller.refresh()
        XCTAssertEqual(model.tracker.data.sessions.map(\.endedAt), [date])
    }

    func testSessionThatEndedWhileClosedIsLoggedOnceAtItsRealEnd() {
        let first = launch()
        first.tracker.addTask(titled: "Write report")
        first.controller.toggle()
        let end = date + 1500
        date += 8 * 3600
        let model = launch()
        XCTAssertEqual(model.tracker.data.sessions.map(\.endedAt), [end])
        XCTAssertEqual(model.tracker.activeTask?.completedFocuses, 1)
        XCTAssertEqual(alerts, [SessionAlert(
            completed: .focus,
            next: .shortBreak,
            startOffer: StartOffer(phase: .shortBreak, madeAt: end)
        )])
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertEqual(keepAwake.last, false)
        XCTAssertEqual(launch().tracker.data.sessions.count, 1)
        XCTAssertEqual(alerts.count, 1)
    }

    func testPausedSessionStaysPausedAfterRelaunch() {
        let first = launch()
        first.controller.toggle()
        date += 600
        first.controller.toggle()
        date += 8 * 3600
        let model = launch()
        XCTAssertFalse(model.controller.timer.isRunning)
        XCTAssertEqual(model.controller.remainingText, "15:00")
        model.controller.toggle()
        date += 60
        model.controller.refresh()
        XCTAssertEqual(model.controller.remainingText, "14:00")
    }

    func testPhaseAndCycleSurviveRelaunch() {
        let first = launch()
        for _ in 0..<6 { finishPhase(first) }
        finishPhase(first)
        let model = launch()
        XCTAssertEqual(model.controller.timer, first.controller.timer)
        XCTAssertEqual(model.controller.timer.phase, .longBreak)
    }

    func testChangedLengthsApplyAfterTheRestoredSession() {
        launch().controller.toggle()
        date += 60
        let shorter = TimerConfiguration(
            focusDuration: 600,
            shortBreakDuration: 120,
            longBreakDuration: 900,
            focusesPerLongBreak: 4
        )
        let model = launch(shorter)
        XCTAssertEqual(model.controller.remainingText, "24:00")
        model.controller.skip()
        XCTAssertEqual(model.controller.remainingText, "02:00")
    }

    func testUnreadableStateStartsFresh() {
        defaults.set(Data("not json".utf8), forKey: TimerStateStore.key)
        XCTAssertEqual(launch().controller.timer, PomodoroTimer())
    }

    func testClockMovedBackWhileClosedNeverExceedsTheSessionLength() {
        launch().controller.toggle()
        date -= 7200
        let model = launch()
        XCTAssertEqual(model.controller.remainingText, "25:00")
        date += 60
        model.controller.refresh()
        XCTAssertEqual(model.controller.remainingText, "24:00")
    }

    func testStaysAwakeOnlyWhileRunning() {
        let model = launch()
        model.controller.refresh()
        XCTAssertEqual(keepAwake, [])
        model.controller.toggle()
        model.controller.refresh()
        XCTAssertEqual(keepAwake, [true])
        model.controller.toggle()
        XCTAssertEqual(keepAwake, [true, false])
        finishPhase(model)
        XCTAssertEqual(keepAwake, [true, false, true, false])
        model.controller.toggle()
        model.controller.resetCycle()
        XCTAssertEqual(keepAwake, [true, false, true, false, true, false])
    }
}
