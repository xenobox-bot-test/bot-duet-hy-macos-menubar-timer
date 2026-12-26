import XCTest
@testable import PomodoroCore

@MainActor
final class StartFocusTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var kept: AppModel?
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "StartFocusTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func launch() -> AppModel {
        let model = AppModel(
            controller: TimerController(timeSource: TimeSource(
                date: { [unowned self] in self.date },
                uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
            )),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            saveTimer: { _ in },
            postAlert: { _ in },
            setKeepAwake: { _ in }
        )
        kept = model
        return model
    }

    private func pass(_ seconds: TimeInterval, _ model: AppModel) {
        date += seconds
        model.controller.refresh()
    }

    func testStartsFromIdleAndCountsTheFocusForThatTask() throws {
        let model = launch()
        model.tracker.addTask(titled: "Write report")
        let book = try XCTUnwrap(model.tracker.addTask(titled: "Read book"))
        model.tracker.startFocus(on: book.id, with: model.controller)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 1500))
        pass(1500, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [book.id])
        XCTAssertEqual(model.tracker.data.activeTaskID, book.id)
    }

    func testSkipsAWaitingOrRunningBreak() throws {
        for startsBreak in [false, true] {
            let model = launch()
            let task = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
            model.controller.toggle()
            pass(1500, model)
            XCTAssertEqual(model.controller.timer.phase, .shortBreak)
            if startsBreak {
                model.controller.toggle()
                pass(100, model)
            }
            model.tracker.startFocus(on: task.id, with: model.controller)
            XCTAssertEqual(model.controller.timer.phase, .focus)
            XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 1500))
            XCTAssertEqual(model.tracker.data.focusTaskID, task.id)
        }
    }

    func testRunningFocusKeepsItsTimeAndMovesToTheTask() throws {
        let model = launch()
        model.tracker.addTask(titled: "Write report")
        let book = try XCTUnwrap(model.tracker.addTask(titled: "Read book"))
        model.controller.toggle()
        let end = date + 1500
        pass(600, model)
        model.tracker.startFocus(on: book.id, with: model.controller)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: end))
        pass(900, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [book.id])
    }

    func testPausedFocusGoesOnWithTheTask() throws {
        let model = launch()
        let task = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        model.controller.toggle()
        pass(600, model)
        model.controller.toggle()
        pass(60, model)
        model.tracker.startFocus(on: task.id, with: model.controller)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 900))
    }

    func testAFocusThatJustEndedStaysWithItsOwnTask() throws {
        let model = launch()
        let report = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        let book = try XCTUnwrap(model.tracker.addTask(titled: "Read book"))
        model.controller.toggle()
        date += 1501
        model.tracker.startFocus(on: book.id, with: model.controller)
        XCTAssertEqual(model.tracker.data.sessions.map(\.taskID), [report.id])
        XCTAssertEqual(model.tracker.data.focusTaskID, book.id)
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 1500))
    }

    func testFinishedOrUnknownTaskDoesNothing() throws {
        let model = launch()
        let task = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        model.tracker.toggleDone(task.id)
        model.tracker.startFocus(on: task.id, with: model.controller)
        model.tracker.startFocus(on: UUID(), with: model.controller)
        XCTAssertEqual(model.controller.timer.status, .idle)
        XCTAssertNil(model.tracker.data.activeTaskID)
    }

    func testPausingFocusLeavesBreaksAndStoppedTimersAlone() {
        let model = launch()
        model.controller.pauseFocus()
        XCTAssertEqual(model.controller.timer.status, .idle)
        model.controller.toggle()
        date += 600
        model.controller.pauseFocus()
        XCTAssertEqual(model.controller.timer.status, .paused(remaining: 900))
        model.controller.pauseFocus()
        XCTAssertEqual(model.controller.timer.status, .paused(remaining: 900))
        model.controller.skip()
        model.controller.toggle()
        model.controller.pauseFocus()
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertTrue(model.controller.timer.isRunning)
    }

    func testPausingAfterTheFocusEndedRecordsItAsDone() {
        let model = launch()
        model.controller.toggle()
        date += 1600
        model.controller.pauseFocus()
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1500])
        XCTAssertEqual(model.controller.timer.status, .idle)
    }
}
