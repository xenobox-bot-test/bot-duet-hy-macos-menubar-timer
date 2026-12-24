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
    }

    private func launch() -> AppModel {
        AppModel(
            controller: TimerController(timeSource: TimeSource(
                date: { [unowned self] in self.date },
                uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
            )),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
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
        for _ in 0..<8 { finishPhase(model) }
        let toShortBreak = SessionAlert(completed: .focus, next: .shortBreak)
        let toFocus = SessionAlert(completed: .shortBreak, next: .focus, taskTitle: "Write report")
        XCTAssertEqual(alerts, [
            toShortBreak, toFocus, toShortBreak, toFocus, toShortBreak, toFocus,
            SessionAlert(completed: .focus, next: .longBreak),
            SessionAlert(completed: .longBreak, next: .focus, taskTitle: "Write report")
        ])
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
