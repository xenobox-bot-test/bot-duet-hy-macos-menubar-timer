import Foundation
@testable import PomodoroCore
import XCTest

@MainActor
final class BreakSummaryTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let suite = "BreakSummaryTests-\(UUID().uuidString)"
    private lazy var file = FileManager.default.temporaryDirectory.appending(path: "\(suite).json")
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: file))
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private lazy var goal = DailyGoal(defaults: defaults)
    private var summary: BreakSummary { BreakSummary(tracker: tracker, goal: goal, now: now) }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: file)
        defaults.removePersistentDomain(forName: suite)
    }

    func testNothingToShowWithoutTasksAndFocus() {
        XCTAssertEqual(summary, .empty)
    }

    func testNamesThePickedTaskAndItsNextOpenStep() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Move")).id
        tracker.addTask(titled: "Call Mina")
        XCTAssertEqual(summary, BreakSummary(task: "Move", step: nil, today: nil))
        tracker.setNote("Moving day\n- [x] Pack books\n- Return the keys\n- Clean", for: id)
        XCTAssertEqual(summary, BreakSummary(task: "Move", step: "Return the keys", today: nil))
        tracker.toggleStep(2, for: id)
        XCTAssertEqual(summary.step, "Clean")
        tracker.toggleStep(3, for: id)
        XCTAssertEqual(summary, BreakSummary(task: "Move", step: nil, today: nil))
    }

    func testTheNextStepIsFinishedOneAtATime() throws {
        tracker.finishNextStep()
        let id = try XCTUnwrap(tracker.addTask(titled: "Move")).id
        tracker.finishNextStep()
        XCTAssertNil(tracker.activeTask?.note)
        tracker.setNote("Moving day\n- [x] Pack books\n- Return the keys\n- Clean", for: id)
        tracker.finishNextStep()
        XCTAssertEqual(tracker.activeTask?.note, "Moving day\n- [x] Pack books\n- [x] Return the keys\n- Clean")
        XCTAssertEqual(summary.step, "Clean")
        tracker.toggleDone(id)
        tracker.finishNextStep()
        XCTAssertEqual(tracker.data.tasks.first?.note, "Moving day\n- [x] Pack books\n- [x] Return the keys\n- Clean")
    }

    func testAPickedTaskThatIsDoneIsNotNext() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Move")).id
        tracker.toggleDone(id)
        XCTAssertNil(summary.task)
    }

    func testCountsTodayAgainstTheGoal() {
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: now - 60))
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: now - 3 * 24 * 3600))
        XCTAssertEqual(summary.today, "1 session, 25 min")
        goal.setTarget(3)
        XCTAssertEqual(summary.today, "1 of 3 sessions")
    }
}
