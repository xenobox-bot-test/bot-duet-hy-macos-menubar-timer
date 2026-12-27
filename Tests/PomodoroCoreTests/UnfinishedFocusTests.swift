import XCTest
@testable import PomodoroCore

@MainActor
final class UnfinishedFocusTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var saved: PomodoroTimer?
    private var alerts = 0
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "UnfinishedFocusTests-\(UUID().uuidString)", directoryHint: .isDirectory)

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

    func testSkippedFocusGoesOnFromWhereItStopped() throws {
        let model = launch()
        let task = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        model.controller.toggle()
        pass(750, model)
        model.controller.changeLength(byMinutes: 5)
        model.controller.skip()
        model.controller.toggle()
        pass(60, model)
        XCTAssertTrue(model.controller.resumeStoppedFocus())
        XCTAssertFalse(model.controller.resumeStoppedFocus())
        XCTAssertEqual(model.controller.timer.phase, .focus)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 1050))
        pass(1050, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1800])
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [task.id])
        XCTAssertEqual(model.controller.timer.completedFocusesInCycle, 1)
    }

    func testResumedFocusCountsForTheTaskPickedMeanwhile() throws {
        let model = launch()
        model.tracker.addTask(titled: "Write report")
        model.controller.toggle()
        pass(600, model)
        model.controller.skip()
        let picked = try XCTUnwrap(model.tracker.addTask(titled: "Read mail"))
        model.tracker.selectTask(picked.id)
        XCTAssertTrue(model.controller.resumeStoppedFocus())
        pass(900, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [picked.id])
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1500])
    }

    func testStoppedFocusIsKeptOnlyUntilTheNextPhaseEndsOrFocusStarts() {
        let model = launch()
        model.controller.toggle()
        pass(600, model)
        model.controller.toggle()
        pass(600, model)
        model.controller.resetPhase()
        XCTAssertEqual(model.controller.stoppedFocus?.status, .paused(remaining: 900))
        model.controller.toggle()
        XCTAssertNil(model.controller.stoppedFocus)
        pass(600, model)
        model.controller.skip()
        XCTAssertNotNil(model.controller.stoppedFocus)
        model.controller.toggle()
        pass(300, model)
        XCTAssertNil(model.controller.stoppedFocus)
        XCTAssertFalse(model.controller.resumeStoppedFocus())
        XCTAssertEqual(model.tracker.unfinishedFocus?.minutes, 10)
    }

    func testSkippedFocusIsOfferedAndLoggedOnce() {
        let model = launch()
        let task = model.tracker.addTask(titled: "Write report")
        model.controller.toggle()
        pass(750, model)
        let end = date
        model.controller.skip()
        XCTAssertEqual(model.tracker.unfinishedFocus, SessionEntry(taskID: task?.id, endedAt: end, minutes: 12))
        XCTAssertEqual(model.tracker.data.sessions.count, 0)
        pass(60, model)
        model.tracker.logUnfinishedFocus(at: date)
        model.tracker.logUnfinishedFocus(at: date)
        XCTAssertNil(model.tracker.unfinishedFocus)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [720])
        XCTAssertEqual(model.tracker.data.sessions.map(\.endedAt), [end])
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [task?.id])
        XCTAssertEqual(model.tracker.data.tasks.map(\.completedFocuses), [1])
        XCTAssertEqual(alerts, 0)
        model.tracker.undoAddedSession()
        XCTAssertEqual(model.tracker.data.sessions.count, 0)
        XCTAssertEqual(model.tracker.data.tasks.map(\.completedFocuses), [0])
    }

    func testResetAndRestartCycleOfferTheFocusToo() {
        let model = launch()
        model.controller.toggle()
        pass(600, model)
        model.controller.resetPhase()
        XCTAssertEqual(model.tracker.unfinishedFocus?.minutes, 10)
        model.controller.toggle()
        XCTAssertNil(model.tracker.unfinishedFocus)
        pass(300, model)
        model.controller.resetCycle()
        XCTAssertEqual(model.tracker.unfinishedFocus?.minutes, 5)
    }

    func testTaskPickedAfterwardsDoesNotTakeTheFocus() {
        let model = launch()
        let first = model.tracker.addTask(titled: "Write report")
        let second = model.tracker.addTask(titled: "Read mail")
        model.controller.toggle()
        pass(600, model)
        model.controller.skip()
        if let second { model.tracker.selectTask(second.id) }
        model.tracker.logUnfinishedFocus(at: date)
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [first?.id])
    }

    func testPausedFocusEndsWhenItWasPaused() {
        let model = launch()
        model.controller.toggle()
        pass(600, model)
        let end = date
        model.controller.toggle()
        pass(3600, model)
        model.controller.skip()
        XCTAssertEqual(model.tracker.unfinishedFocus, SessionEntry(taskID: nil, endedAt: end, minutes: 10))
    }

    func testFocusIsLoggedEvenIfTheClockWentBack() {
        let model = launch()
        model.controller.toggle()
        pass(600, model)
        model.controller.skip()
        date -= 60
        model.tracker.logUnfinishedFocus(at: date)
        XCTAssertNil(model.tracker.unfinishedFocus)
        XCTAssertEqual(model.tracker.data.sessions.map(\.endedAt), [date])
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [600])
    }

    func testRestoringRecordsDropsTheOffer() {
        let model = launch()
        model.controller.toggle()
        pass(600, model)
        model.controller.skip()
        model.tracker.replaceData(with: TrackerData(), keepsFocusTask: true)
        XCTAssertNil(model.tracker.unfinishedFocus)
    }

    func testBreaksIdleTimersAndShortFocusesOfferNothing() {
        let model = launch()
        model.controller.skip()
        XCTAssertNil(model.tracker.unfinishedFocus)
        model.controller.toggle()
        pass(120, model)
        model.controller.skip()
        XCTAssertNil(model.tracker.unfinishedFocus)
        model.controller.toggle()
        pass(59, model)
        model.controller.skip()
        XCTAssertNil(model.tracker.unfinishedFocus)
    }

    func testFinishedFocusIsRecordedInsteadOfOffered() {
        let model = launch()
        model.controller.toggle()
        date += 1501
        model.controller.skip()
        XCTAssertNil(model.tracker.unfinishedFocus)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1500])
    }

    func testOfferStaysThroughTheBreakUntilTheNextFocus() {
        let model = launch()
        model.controller.toggle()
        pass(600, model)
        model.controller.skip()
        model.controller.toggle()
        pass(300, model)
        XCTAssertEqual(model.tracker.unfinishedFocus?.minutes, 10)
        model.controller.toggle()
        XCTAssertNil(model.tracker.unfinishedFocus)
    }
}
