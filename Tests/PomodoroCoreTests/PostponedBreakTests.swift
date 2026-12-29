import XCTest
@testable import PomodoroCore

@MainActor
final class PostponedBreakTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var alerts: [SessionAlert] = []
    private var isAwake = false
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PostponedBreakTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var model = AppModel(
        controller: TimerController(timeSource: TimeSource(
            date: { [unowned self] in self.date },
            uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
        )),
        tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
        saveTimer: { _ in },
        postAlert: { [unowned self] in self.alerts.append($0) },
        setKeepAwake: { [unowned self] in self.isAwake = $0 }
    )
    private var controller: TimerController { model.controller }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func pass(_ seconds: TimeInterval) {
        date += seconds
        model.tick()
    }

    private func finishFocus() {
        controller.toggle()
        pass(1500)
        XCTAssertTrue(controller.timer.phase.isBreak)
    }

    func testBreakStartsAfterFiveMoreMinutesThatCountAsFocus() {
        finishFocus()
        let end = date
        XCTAssertTrue(controller.canPostponeBreak)
        XCTAssertFalse(isAwake)
        controller.postponeBreak()
        XCTAssertEqual(controller.postponedUntil, end + 300)
        XCTAssertFalse(controller.canPostponeBreak)
        XCTAssertTrue(isAwake)
        alerts = []
        pass(299)
        XCTAssertFalse(controller.timer.isRunning)
        XCTAssertEqual(alerts, [])
        pass(1)
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(controller.timer.phase, .shortBreak)
        XCTAssertEqual(controller.timer.remaining(at: date), 300)
        XCTAssertNil(controller.postponedUntil)
        XCTAssertTrue(isAwake)
        XCTAssertEqual(alerts.count, 1)
        XCTAssertNil(alerts.first?.startOffer)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1800])
        XCTAssertEqual(model.tracker.data.sessions.map(\.endedAt), [end + 300])
    }

    func testThePostponedBreakCanBePostponedAgain() {
        finishFocus()
        controller.postponeBreak()
        pass(300)
        XCTAssertEqual(alerts.last?.offersPostponement, true)
        controller.postponeBreak()
        XCTAssertEqual(controller.postponedUntil, date + 300)
        pass(300)
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [2100])
    }

    func testABreakThatJustStartedGoesBackToItsFullLength() {
        finishFocus()
        controller.toggle()
        pass(20)
        controller.postponeBreak()
        XCTAssertEqual(controller.timer.status, .idle)
        pass(300)
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(controller.timer.remaining(at: date), 300)
    }

    func testIsOfferedOnlyInTheFirstMinuteAfterFocus() {
        XCTAssertFalse(controller.canPostponeBreak)
        finishFocus()
        pass(60)
        XCTAssertTrue(controller.canPostponeBreak)
        pass(1)
        XCTAssertFalse(controller.canPostponeBreak)
        controller.postponeBreak()
        XCTAssertNil(controller.postponedUntil)
        controller.skip()
        controller.skip()
        XCTAssertTrue(controller.timer.phase.isBreak)
        XCTAssertFalse(controller.canPostponeBreak)
    }

    func testStartingSkippingOrResettingCallsItOff() {
        for step in [controller.toggle, controller.skip, controller.resetPhase, controller.resetCycle] {
            controller.resetCycle()
            finishFocus()
            controller.postponeBreak()
            XCTAssertNotNil(controller.postponedUntil)
            step()
            XCTAssertNil(controller.postponedUntil)
            XCTAssertEqual(isAwake, controller.timer.isRunning)
            pass(1)
        }
    }

    func testDoesNotStartLongAfterItsTime() {
        finishFocus()
        controller.postponeBreak()
        alerts = []
        pass(3600)
        XCTAssertNil(controller.postponedUntil)
        XCTAssertFalse(controller.timer.isRunning)
        XCTAssertFalse(isAwake)
        XCTAssertEqual(alerts, [])
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1500])
    }
}
