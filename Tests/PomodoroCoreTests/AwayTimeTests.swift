import XCTest
@testable import PomodoroCore

@MainActor
final class AwayTimeTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var lastTouch = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "AwayTimeTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var model = AppModel(
        controller: TimerController(timeSource: TimeSource(
            date: { [unowned self] in self.date },
            uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
        )),
        tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
        saveTimer: { _ in },
        postAlert: { _ in },
        setKeepAwake: { _ in },
        idleTime: { [unowned self] in self.date.timeIntervalSince(self.lastTouch) }
    )
    private var controller: TimerController { model.controller }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func work(minutes: Int) {
        for _ in 0..<minutes {
            date += 60
            lastTouch = date
            model.tick()
        }
    }

    private func leave(minutes: Int) {
        for _ in 0..<minutes {
            date += 60
            model.tick()
        }
    }

    private func comeBack() {
        date += 1
        lastTouch = date
        model.tick()
    }

    func testTimeAwayIsTakenOutOfTheRunningFocus() {
        controller.toggle()
        work(minutes: 5)
        leave(minutes: 8)
        XCTAssertNil(controller.minutesAway)
        comeBack()
        XCTAssertEqual(controller.minutesAway, 8)
        XCTAssertEqual(controller.timer.remaining(at: date), 12 * 60 - 1)
        controller.takeOutAwayTime()
        XCTAssertNil(controller.minutesAway)
        XCTAssertEqual(controller.timer.remaining(at: date), 20 * 60 - 1)
        XCTAssertEqual(controller.timer.phaseDuration, 1500)
        work(minutes: 20)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1500])
    }

    func testShortBreaksFromTheKeyboardAreLeftAlone() {
        controller.toggle()
        leave(minutes: 4)
        comeBack()
        leave(minutes: 4)
        comeBack()
        XCTAssertNil(controller.minutesAway)
    }

    func testTimeAwayAddsUpUntilItIsAnswered() {
        controller.toggle()
        leave(minutes: 6)
        comeBack()
        work(minutes: 1)
        leave(minutes: 5)
        comeBack()
        XCTAssertEqual(controller.minutesAway, 11)
        let left = controller.timer.remaining(at: date)
        controller.keepAwayTime()
        XCTAssertNil(controller.minutesAway)
        XCTAssertEqual(controller.timer.remaining(at: date), left)
        work(minutes: 1)
        XCTAssertNil(controller.minutesAway)
    }

    func testOnlyTheRunningFocusCounts() {
        leave(minutes: 30)
        controller.toggle()
        comeBack()
        XCTAssertNil(controller.minutesAway)
        controller.toggle()
        leave(minutes: 30)
        comeBack()
        controller.toggle()
        comeBack()
        XCTAssertNil(controller.minutesAway)
        controller.skip()
        controller.toggle()
        XCTAssertTrue(controller.timer.phase.isBreak)
        leave(minutes: 4)
        comeBack()
        XCTAssertNil(controller.minutesAway)
    }

    func testTheOfferEndsWithTheFocus() {
        controller.toggle()
        leave(minutes: 10)
        comeBack()
        XCTAssertEqual(controller.minutesAway, 10)
        controller.toggle()
        model.tick()
        XCTAssertNil(controller.minutesAway)
        controller.toggle()
        XCTAssertEqual(controller.minutesAway, 10)
        controller.resetPhase()
        model.tick()
        controller.toggle()
        comeBack()
        XCTAssertNil(controller.minutesAway)
        controller.takeOutAwayTime()
        XCTAssertEqual(controller.timer.remaining(at: date), 1499)
    }
}
