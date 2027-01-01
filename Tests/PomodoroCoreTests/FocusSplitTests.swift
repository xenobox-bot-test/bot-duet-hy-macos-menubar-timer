import XCTest
@testable import PomodoroCore

@MainActor
final class FocusSplitTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "FocusSplitTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
    private lazy var controller = TimerController(timeSource: TimeSource(
        date: { [unowned self] in self.date },
        uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
    ))
    private lazy var model = AppModel(
        controller: controller,
        tracker: tracker,
        saveTimer: { _ in },
        postAlert: { _ in },
        setKeepAwake: { _ in }
    )
    private var ids: [UUID] { tracker.data.tasks.map(\.id) }

    override func setUp() async throws {
        _ = model
        for title in ["Write report", "Read book", "Call bank"] { tracker.addTask(titled: title) }
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func pass(_ minutes: Double) {
        date += minutes * 60
        controller.refresh()
    }

    func testTheEarlierTaskKeepsItsTimeAndTheRestGoesToTheNewOne() {
        controller.toggle()
        let end = controller.timer.endsAt
        pass(10)
        XCTAssertNil(controller.offeredSplit)
        tracker.selectTask(ids[1])
        pass(2)
        XCTAssertEqual(controller.offeredSplit?.taskID, ids[0])
        XCTAssertEqual(controller.offeredSplit?.minutes, 10)
        tracker.keepSplit(offeredBy: controller)
        XCTAssertNil(controller.offeredSplit)
        XCTAssertEqual(controller.timer.endsAt, end)
        XCTAssertEqual(controller.timer.phaseDuration, 15 * 60)
        pass(13)
        XCTAssertTrue(controller.timer.phase.isBreak)
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [600, 900])
        XCTAssertEqual(tracker.data.sessions.map(\.taskID), [ids[0], ids[1]])
        XCTAssertEqual(tracker.data.sessions[0].endedAt, tracker.data.sessions[1].startedAt)
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1, 1, 0])
        XCTAssertEqual(controller.timer.completedFocusesInCycle, 1)
    }

    func testWithoutAnAnswerTheWholeFocusGoesToTheNewTask() {
        controller.toggle()
        pass(10)
        tracker.selectTask(ids[1])
        controller.dismissSplit()
        XCTAssertNil(controller.offeredSplit)
        pass(15)
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [1500])
        XCTAssertEqual(tracker.data.sessions.map(\.taskID), [ids[1]])
    }

    func testTheFirstTaskIsOfferedUntilItIsChosenAgain() {
        controller.toggle()
        pass(10)
        tracker.selectTask(ids[1])
        pass(3)
        tracker.selectTask(ids[2])
        XCTAssertEqual(controller.offeredSplit?.taskID, ids[0])
        XCTAssertEqual(controller.offeredSplit?.minutes, 10)
        tracker.selectTask(ids[0])
        XCTAssertNil(controller.offeredSplit)
    }

    func testNothingIsOfferedForShortPartsOrOutsideFocus() {
        tracker.selectTask(ids[1])
        XCTAssertNil(controller.offeredSplit)
        controller.toggle()
        pass(0.5)
        tracker.selectTask(ids[2])
        XCTAssertNil(controller.offeredSplit)
        pass(24)
        tracker.selectTask(ids[0])
        XCTAssertNil(controller.offeredSplit)
        pass(0.5)
        XCTAssertTrue(controller.timer.phase.isBreak)
        controller.toggle()
        pass(2)
        tracker.selectTask(ids[1])
        XCTAssertNil(controller.offeredSplit)
    }

    func testAPausedFocusIsSplitWhereItWasPaused() {
        controller.toggle()
        pass(10)
        controller.toggle()
        let paused = date
        pass(30)
        tracker.selectTask(ids[1])
        tracker.keepSplit(offeredBy: controller)
        XCTAssertEqual(tracker.data.sessions.map(\.endedAt), [paused])
        XCTAssertEqual(controller.timer.remaining(at: date), 15 * 60)
        XCTAssertEqual(controller.progress, 0)
        controller.toggle()
        pass(15)
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [600, 900])
    }

    func testTheOfferEndsWithTheFocus() {
        controller.toggle()
        pass(10)
        tracker.selectTask(ids[1])
        controller.skip()
        XCTAssertNil(controller.offeredSplit)
        tracker.keepSplit(offeredBy: controller)
        XCTAssertEqual(tracker.data.sessions, [])
    }
}
