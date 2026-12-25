import XCTest
@testable import PomodoroCore

@MainActor
final class SessionLengthTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var saved: PomodoroTimer?
    private var alerts = 0
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "SessionLengthTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func launch(_ configuration: TimerConfiguration = .standard) -> AppModel {
        AppModel(
            controller: TimerController(
                configuration: configuration,
                savedTimer: saved,
                timeSource: TimeSource(
                    date: { [unowned self] in self.date },
                    uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
                )
            ),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            saveTimer: { [unowned self] in self.saved = $0 },
            postAlert: { [unowned self] _ in self.alerts += 1 },
            setKeepAwake: { _ in }
        )
    }

    private func pass(_ seconds: TimeInterval, _ model: AppModel) {
        date += seconds
        model.controller.refresh()
    }

    func testExtendedFocusEndsLaterAndIsLoggedWithItsRealLength() {
        let model = launch()
        let start = date
        model.controller.toggle()
        pass(600, model)
        model.controller.changeLength(byMinutes: 5)
        XCTAssertEqual(model.controller.remainingText, "20:00")
        XCTAssertEqual(model.controller.progress, 1.0 / 3, accuracy: 0.0001)
        pass(900, model)
        XCTAssertEqual(model.tracker.data.sessions.count, 0)
        XCTAssertEqual(alerts, 0)
        pass(300, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1800])
        XCTAssertEqual(model.tracker.data.sessions.map(\.endedAt), [start + 1800])
        XCTAssertEqual(alerts, 1)
        XCTAssertEqual(DailyStatistics(sessions: model.tracker.data.sessions, day: date).focusTime, 1800)
    }

    func testShortenedFocusIsLoggedWithItsRealLength() {
        let model = launch()
        let start = date
        model.controller.toggle()
        pass(600, model)
        model.controller.changeLength(byMinutes: -5)
        XCTAssertEqual(model.controller.remainingText, "10:00")
        pass(600, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1200])
        XCTAssertEqual(model.tracker.data.sessions.map(\.endedAt), [start + 1200])
    }

    func testEndTimeFollowsTheRunningSession() {
        let model = launch()
        let start = date
        XCTAssertNil(model.controller.timer.endsAt)
        model.controller.toggle()
        XCTAssertEqual(model.controller.timer.endsAt, start + 1500)
        pass(60, model)
        model.controller.changeLength(byMinutes: 5)
        XCTAssertEqual(model.controller.timer.endsAt, start + 1800)
        model.controller.toggle()
        XCTAssertNil(model.controller.timer.endsAt)
        pass(600, model)
        model.controller.toggle()
        XCTAssertEqual(model.controller.timer.endsAt, start + 2400)
    }

    func testOnlyTheCurrentSessionChanges() {
        let model = launch()
        model.controller.toggle()
        model.controller.changeLength(byMinutes: 5)
        XCTAssertEqual(model.controller.timer.phaseDuration, 1800)
        pass(1800, model)
        XCTAssertEqual(model.controller.timer.phaseDuration, 300)
        model.controller.skip()
        XCTAssertEqual(model.controller.timer.phaseDuration, 1500)
        model.controller.toggle()
        model.controller.changeLength(byMinutes: 5)
        model.controller.resetPhase()
        XCTAssertEqual(model.controller.timer.phaseDuration, 1500)
    }

    func testPausedSessionChangesAndResumes() {
        let model = launch()
        model.controller.toggle()
        pass(600, model)
        model.controller.toggle()
        model.controller.changeLength(byMinutes: 5)
        XCTAssertFalse(model.controller.timer.isRunning)
        XCTAssertEqual(model.controller.remainingText, "20:00")
        pass(3600, model)
        model.controller.toggle()
        pass(1200, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1800])
    }

    func testBreakChangesToo() {
        let model = launch()
        model.controller.skip()
        model.controller.toggle()
        model.controller.changeLength(byMinutes: 5)
        XCTAssertEqual(model.controller.remainingText, "10:00")
        model.controller.changeLength(byMinutes: -5)
        XCTAssertEqual(model.controller.remainingText, "05:00")
        XCTAssertFalse(model.controller.canChangeLength(byMinutes: -5))
    }

    func testIdleTimerDoesNotChange() {
        let model = launch()
        XCTAssertFalse(model.controller.canChangeLength(byMinutes: 5))
        XCTAssertFalse(model.controller.canChangeLength(byMinutes: -5))
        model.controller.changeLength(byMinutes: 5)
        XCTAssertEqual(model.controller.timer, PomodoroTimer())
    }

    func testShorteningNeverEndsTheSession() {
        let model = launch()
        model.controller.toggle()
        pass(1200, model)
        XCTAssertFalse(model.controller.canChangeLength(byMinutes: -5))
        model.controller.changeLength(byMinutes: -5)
        XCTAssertEqual(model.controller.remainingText, "05:00")
        model.controller.changeLength(byMinutes: 5)
        XCTAssertTrue(model.controller.canChangeLength(byMinutes: -5))
    }

    func testLengthStopsAtThreeHours() {
        let model = launch(TimerConfiguration(
            focusDuration: 175 * 60,
            shortBreakDuration: 300,
            longBreakDuration: 900,
            focusesPerLongBreak: 4
        ))
        model.controller.toggle()
        model.controller.changeLength(byMinutes: 5)
        XCTAssertEqual(model.controller.timer.phaseDuration, 180 * 60)
        XCTAssertFalse(model.controller.canChangeLength(byMinutes: 5))
        model.controller.changeLength(byMinutes: 5)
        XCTAssertEqual(model.controller.timer.phaseDuration, 180 * 60)
    }

    func testPressAfterTheEndRecordsTheSessionAndLeavesTheBreakAlone() {
        let model = launch(TimerConfiguration(
            focusDuration: 1500,
            shortBreakDuration: 300,
            longBreakDuration: 900,
            focusesPerLongBreak: 4,
            startsBreaksAutomatically: true
        ))
        model.controller.toggle()
        date += 1501
        model.controller.changeLength(byMinutes: 5)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1500])
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertEqual(model.controller.timer.phaseDuration, 300)
        XCTAssertEqual(model.controller.remainingText, "04:59")
    }

    func testChangedLengthSurvivesRelaunch() {
        let first = launch()
        first.controller.toggle()
        first.controller.changeLength(byMinutes: 5)
        date += 600
        let model = launch()
        XCTAssertEqual(model.controller.remainingText, "20:00")
        pass(1200, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1800])
    }
}
