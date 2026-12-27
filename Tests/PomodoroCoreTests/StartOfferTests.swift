import XCTest
@testable import PomodoroCore

@MainActor
final class StartOfferTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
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

    private func launch(startsBreaks: Bool = false) -> AppModel {
        AppModel(
            controller: TimerController(
                configuration: TimerConfiguration(
                    focusDuration: 1500,
                    shortBreakDuration: 300,
                    longBreakDuration: 900,
                    focusesPerLongBreak: 4,
                    startsBreaksAutomatically: startsBreaks,
                    startsFocusAutomatically: false
                ),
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
        model.tick()
    }

    private func finishPhase(_ model: AppModel) throws -> StartOffer {
        model.controller.toggle()
        pass(model.controller.timer.phaseDuration, model)
        return try XCTUnwrap(alerts.last?.startOffer)
    }

    func testAlertStartsTheWaitingBreakAndThenTheFocus() throws {
        let model = launch()
        let breakOffer = try finishPhase(model)
        XCTAssertEqual(breakOffer, StartOffer(phase: .shortBreak, madeAt: date))
        model.accept(breakOffer)
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 300))
        pass(300, model)
        let focusOffer = try XCTUnwrap(alerts.last?.startOffer)
        let task = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        model.accept(focusOffer)
        pass(1500, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.phase), [.focus, .shortBreak, .focus])
        XCTAssertEqual(model.tracker.data.sessions.last?.taskID, task.id)
    }

    func testLatePressStartsAFullPhaseFromThePress() throws {
        let model = launch()
        let offer = try finishPhase(model)
        pass(3 * 3600, model)
        model.accept(offer)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 300))
        XCTAssertEqual(model.tracker.data.sessions.count, 1)
    }

    func testPressAfterRelaunchStartsTheWaitingPhase() throws {
        let offer = try finishPhase(launch())
        date += 3600
        uptime = 0
        let model = launch()
        model.accept(offer)
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 300))
    }

    func testPressDoesNothingOnceThePhaseHasStarted() throws {
        let model = launch()
        let offer = try finishPhase(model)
        model.controller.toggle()
        pass(100, model)
        let running = model.controller.timer
        model.accept(offer)
        XCTAssertEqual(model.controller.timer, running)
        model.controller.toggle()
        let paused = model.controller.timer
        model.accept(offer)
        XCTAssertEqual(model.controller.timer, paused)
        XCTAssertEqual(paused.status, .paused(remaining: 200))
    }

    func testPressingTwiceDoesNotPause() throws {
        let model = launch()
        let offer = try finishPhase(model)
        model.accept(offer)
        pass(1, model)
        model.accept(offer)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 299))
    }

    func testOldAlertDoesNotStartALaterPhase() throws {
        let model = launch()
        let first = try finishPhase(model)
        model.controller.skip()
        model.accept(first)
        XCTAssertEqual(model.controller.timer.phase, .focus)
        XCTAssertEqual(model.controller.timer.status, .idle)
        let second = try finishPhase(model)
        XCTAssertEqual(second.phase, .shortBreak)
        model.accept(first)
        XCTAssertEqual(model.controller.timer.status, .idle)
        model.accept(second)
        XCTAssertTrue(model.controller.timer.isRunning)
    }

    func testAlertStillStartsTheBreakAfterTheFocusWasMadeLonger() throws {
        let model = launch()
        let task = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        let end = date + 1500
        let offer = try finishPhase(model)
        XCTAssertNil(FocusOvertime(controller: model.controller, tracker: model.tracker))
        pass(7 * 60 + 20, model)
        let overtime = try XCTUnwrap(FocusOvertime(controller: model.controller, tracker: model.tracker))
        XCTAssertEqual(overtime.minutes, 7)
        overtime.add()
        overtime.add()
        XCTAssertEqual(model.tracker.data.sessions.map(\.endedAt), [end + 420])
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1920])
        XCTAssertEqual(model.tracker.activeTask?.id, task.id)
        XCTAssertEqual(model.tracker.activeTask?.completedFocuses, 1)
        XCTAssertNil(FocusOvertime(controller: model.controller, tracker: model.tracker))
        pass(60, model)
        XCTAssertEqual(FocusOvertime(controller: model.controller, tracker: model.tracker)?.minutes, 1)
        model.accept(offer)
        XCTAssertTrue(model.controller.timer.isRunning)
        XCTAssertNil(FocusOvertime(controller: model.controller, tracker: model.tracker))
        pass(300 + 120, model)
        XCTAssertEqual(model.controller.minutesWaiting, 2)
        XCTAssertNil(FocusOvertime(controller: model.controller, tracker: model.tracker))
    }

    func testNoButtonWhenTheNextPhaseStartsByItself() throws {
        let model = launch(startsBreaks: true)
        model.controller.toggle()
        pass(1500, model)
        XCTAssertTrue(model.controller.timer.isRunning)
        XCTAssertEqual(alerts.count, 1)
        XCTAssertNil(alerts[0].startOffer)
        pass(300, model)
        XCTAssertEqual(alerts[1].startOffer?.phase, .focus)
    }

    func testButtonStaysWhenSleepStoppedTheAutomaticStart() throws {
        let model = launch(startsBreaks: true)
        model.controller.toggle()
        pass(8 * 3600, model)
        let offer = try XCTUnwrap(alerts.last?.startOffer)
        XCTAssertEqual(offer.phase, .shortBreak)
        model.accept(offer)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 300))
    }

    func testOfferSurvivesTheNotification() {
        let offer = StartOffer(phase: .longBreak, madeAt: date + 0.123456)
        XCTAssertEqual(StartOffer(userInfo: offer.userInfo), offer)
        XCTAssertNil(StartOffer(userInfo: [:]))
        XCTAssertNil(StartOffer(userInfo: ["phase": "nap", "madeAt": 0.0]))
    }
}
