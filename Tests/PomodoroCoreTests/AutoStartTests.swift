import XCTest
@testable import PomodoroCore

@MainActor
final class AutoStartTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private lazy var date = start
    private var uptime: TimeInterval = 0
    private var alerts: [SessionAlert] = []
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var defaults = UserDefaults(suiteName: folder.lastPathComponent)!
    private lazy var timerState = TimerStateStore(defaults: defaults)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: folder.lastPathComponent)
    }

    private func configuration(breaks: Bool, focus: Bool) -> TimerConfiguration {
        TimerConfiguration(
            focusDuration: 1500,
            shortBreakDuration: 300,
            longBreakDuration: 900,
            focusesPerLongBreak: 4,
            startsBreaksAutomatically: breaks,
            startsFocusAutomatically: focus
        )
    }

    private func launch(breaks: Bool = true, focus: Bool = true) -> AppModel {
        AppModel(
            controller: TimerController(
                configuration: configuration(breaks: breaks, focus: focus),
                savedTimer: timerState.load(),
                timeSource: TimeSource(
                    date: { [unowned self] in self.date },
                    uptime: { [unowned self] in self.uptime }
                )
            ),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            saveTimer: timerState.save,
            postAlert: { [unowned self] in self.alerts.append($0) },
            setKeepAwake: { _ in }
        )
    }

    private func pass(_ seconds: TimeInterval, _ model: AppModel) {
        date += seconds
        uptime += seconds
        for _ in 0..<5 { model.tick() }
    }

    private func phases(_ model: AppModel) -> [SessionPhase] {
        model.tracker.data.sessions.map(\.phase)
    }

    func testNothingStartsByItselfByDefault() throws {
        XCTAssertFalse(TimerConfiguration.standard.startsBreaksAutomatically)
        XCTAssertFalse(TimerConfiguration.standard.startsFocusAutomatically)
        let saved = #"{"focusDuration":1500,"shortBreakDuration":300,"longBreakDuration":900,"focusesPerLongBreak":4}"#
        XCTAssertEqual(try JSONDecoder().decode(TimerConfiguration.self, from: Data(saved.utf8)), .standard)
        let model = launch(breaks: false, focus: false)
        model.controller.toggle()
        pass(1500, model)
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertEqual(model.controller.timer.status, .idle)
    }

    func testSettingsSurviveSaving() throws {
        let store = ConfigurationStore(defaults: defaults)
        for (breaks, focus) in [(true, false), (false, true), (true, true)] {
            store.save(configuration(breaks: breaks, focus: focus))
            XCTAssertEqual(store.load(), configuration(breaks: breaks, focus: focus))
        }
    }

    func testOnlyBreaksStartWhenOnlyBreaksAreOn() {
        let model = launch(focus: false)
        model.controller.toggle()
        pass(1500, model)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: start + 1800))
        pass(300, model)
        XCTAssertEqual(model.controller.timer.phase, .focus)
        XCTAssertEqual(model.controller.timer.status, .idle)
    }

    func testOnlyFocusStartsWhenOnlyFocusIsOn() {
        let model = launch(breaks: false)
        model.controller.toggle()
        pass(1500, model)
        XCTAssertEqual(model.controller.timer.status, .idle)
        model.controller.toggle()
        pass(300, model)
        XCTAssertEqual(model.controller.timer.phase, .focus)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: start + 3300))
    }

    func testWholeCycleRunsWithoutGapsOrDrift() {
        let model = launch()
        model.controller.toggle()
        while date < start + 7800 { pass(0.7, model) }
        XCTAssertEqual(phases(model), [
            .focus, .shortBreak, .focus, .shortBreak, .focus, .shortBreak, .focus, .longBreak
        ])
        XCTAssertEqual(
            model.tracker.data.sessions.map { $0.endedAt.timeIntervalSince(start) },
            [1500, 1800, 3300, 3600, 5100, 5400, 6900, 7800]
        )
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: start + 9300))
    }

    func testSleepingThroughManyPhasesRecordsOnlyTheOneThatWasRunning() {
        let model = launch()
        model.controller.toggle()
        pass(60, model)
        pass(8 * 3600, model)
        XCTAssertEqual(phases(model), [.focus])
        XCTAssertEqual(model.tracker.data.sessions.map(\.endedAt), [start + 1500])
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertEqual(model.controller.timer.status, .idle)
        XCTAssertEqual(alerts.count, 1)
    }

    func testSleepingDuringABreakDoesNotRecordAFocus() {
        let model = launch()
        model.controller.toggle()
        pass(1500, model)
        pass(8 * 3600, model)
        XCTAssertEqual(phases(model), [.focus, .shortBreak])
        XCTAssertEqual(model.controller.timer.phase, .focus)
        XCTAssertEqual(model.controller.timer.status, .idle)
    }

    func testQuittingThroughManyPhasesRecordsOnlyTheOneThatWasRunning() {
        launch().controller.toggle()
        date += 8 * 3600
        uptime = 0
        let model = launch()
        for _ in 0..<5 { model.tick() }
        XCTAssertEqual(phases(model), [.focus])
        XCTAssertEqual(model.controller.timer.status, .idle)
        XCTAssertEqual(phases(launch()), [.focus])
    }

    func testNextPhaseStartsOnlyWithinAMinuteOfTheEnd() {
        for (late, isRunning) in [(60.0, true), (61.0, false)] {
            var timer = PomodoroTimer(configuration: configuration(breaks: true, focus: true))
            timer.start(at: start)
            XCTAssertEqual(timer.tick(at: start + 1500 + late)?.endedAt, start + 1500)
            XCTAssertEqual(timer.phase, .shortBreak)
            XCTAssertEqual(timer.isRunning, isRunning)
        }
    }

    func testClockChangeDoesNotStopTheNextPhase() {
        let model = launch()
        model.controller.toggle()
        pass(600, model)
        date += 7200
        pass(900, model)
        XCTAssertEqual(phases(model), [.focus])
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertEqual(model.controller.remainingText, "05:00")
        XCTAssertTrue(model.controller.timer.isRunning)
    }

    func testSkipAndPauseLeaveTheNextPhaseWaiting() {
        let skipped = launch()
        skipped.controller.toggle()
        skipped.controller.skip()
        XCTAssertEqual(skipped.controller.timer.phase, .shortBreak)
        XCTAssertEqual(skipped.controller.timer.status, .idle)
        skipped.controller.resetCycle()
        skipped.controller.toggle()
        date += 1501
        uptime += 1501
        skipped.controller.toggle()
        XCTAssertEqual(phases(skipped), [.focus])
        XCTAssertEqual(skipped.controller.timer.status, .idle)
    }

    func testAutomaticFocusIsCreditedToTheTaskChosenDuringTheBreak() throws {
        let model = launch()
        let first = try XCTUnwrap(model.tracker.addTask(titled: "First"))
        let second = try XCTUnwrap(model.tracker.addTask(titled: "Second"))
        model.controller.toggle()
        pass(1500, model)
        model.tracker.selectTask(second.id)
        pass(300, model)
        pass(1500, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [first.id, nil, second.id])
        XCTAssertEqual(alerts, [
            SessionAlert(completed: .focus, next: .shortBreak),
            SessionAlert(completed: .shortBreak, next: .focus, taskTitle: "Second", nextHasStarted: true),
            SessionAlert(completed: .focus, next: .shortBreak)
        ])
        XCTAssertEqual(alerts[1].body, "Focus has started: Second")
    }
}
