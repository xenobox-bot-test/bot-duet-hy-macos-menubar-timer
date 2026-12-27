import XCTest
@testable import PomodoroCore

@MainActor
final class TimerControllerTests: XCTestCase {
    private final class TestClock {
        var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    }

    private func makeController(_ clock: TestClock) -> TimerController {
        TimerController(
            configuration: TimerConfiguration(
                focusDuration: 100,
                shortBreakDuration: 20,
                longBreakDuration: 60,
                focusesPerLongBreak: 2
            ),
            timeSource: TimeSource(
                date: { clock.date },
                uptime: { clock.date.timeIntervalSinceReferenceDate }
            )
        )
    }

    func testTextAndProgressFollowClock() {
        let clock = TestClock()
        let controller = makeController(clock)
        XCTAssertEqual(controller.remainingText, "01:40")
        XCTAssertEqual(controller.progress, 0)
        controller.toggle()
        clock.date += 25
        controller.refresh()
        XCTAssertEqual(controller.remainingText, "01:15")
        XCTAssertEqual(controller.progress, 0.25, accuracy: 0.0001)
    }

    func testTogglePausesAndResumes() {
        let clock = TestClock()
        let controller = makeController(clock)
        controller.toggle()
        clock.date += 40
        controller.toggle()
        XCTAssertFalse(controller.timer.isRunning)
        clock.date += 300
        controller.refresh()
        XCTAssertEqual(controller.remainingText, "01:00")
        controller.toggle()
        XCTAssertTrue(controller.timer.isRunning)
    }

    func testPauseTimeIsKnownUntilTheTimerGoesOn() {
        let clock = TestClock()
        let controller = makeController(clock)
        controller.toggle()
        clock.date += 40
        XCTAssertNil(controller.pausedSince)
        controller.toggle()
        let pause = clock.date
        clock.date += 12 * 3600
        controller.refresh()
        XCTAssertEqual(controller.pausedSince, pause)
        clock.date += 1
        controller.refresh()
        XCTAssertNil(controller.pausedSince)
        controller.toggle()
        XCTAssertNil(controller.pausedSince)
        controller.toggle()
        XCTAssertEqual(controller.pausedSince, clock.date)
        controller.skip()
        XCTAssertNil(controller.pausedSince)
    }

    func testRefreshPastEndRecordsCompletionOnce() {
        let clock = TestClock()
        let controller = makeController(clock)
        let start = clock.date
        controller.toggle()
        clock.date += 150
        controller.refresh()
        XCTAssertEqual(
            controller.lastCompletion,
            PomodoroTimer.Completion(phase: .focus, duration: 100, endedAt: start + 100)
        )
        XCTAssertEqual(controller.timer.phase, .shortBreak)
        XCTAssertEqual(controller.remainingText, "00:20")
        controller.refresh()
        XCTAssertEqual(controller.timer.completedFocusesInCycle, 1)
    }

    func testWaitingTimeCountsFromTheEndForAnHour() {
        let clock = TestClock()
        let controller = makeController(clock)
        clock.date += 600
        controller.refresh()
        XCTAssertNil(controller.minutesWaiting)
        controller.toggle()
        clock.date += 100 + 59
        controller.refresh()
        XCTAssertNil(controller.minutesWaiting)
        clock.date += 1
        controller.refresh()
        XCTAssertEqual(controller.minutesWaiting, 1)
        clock.date += 59 * 60
        controller.refresh()
        XCTAssertEqual(controller.minutesWaiting, 60)
        clock.date += 60
        controller.refresh()
        XCTAssertNil(controller.minutesWaiting)
    }

    func testWaitingTimeEndsWhenTheNextPhaseStartsOrIsSkipped() {
        let clock = TestClock()
        let controller = makeController(clock)
        controller.toggle()
        clock.date += 220
        controller.refresh()
        XCTAssertEqual(controller.minutesWaiting, 2)
        controller.skip()
        XCTAssertEqual(controller.timer.phase, .focus)
        XCTAssertNil(controller.minutesWaiting)
        controller.toggle()
        XCTAssertNil(controller.minutesWaiting)
        controller.toggle()
        clock.date += 120
        controller.refresh()
        XCTAssertNil(controller.minutesWaiting)
    }

    func testSkipDoesNotRecordCompletion() {
        let controller = makeController(TestClock())
        controller.toggle()
        controller.skip()
        XCTAssertNil(controller.lastCompletion)
        XCTAssertEqual(controller.timer.phase, .shortBreak)
    }

    func testResetCycleReturnsToFocus() {
        let controller = makeController(TestClock())
        controller.skip()
        controller.resetCycle()
        XCTAssertEqual(controller.timer.phase, .focus)
        XCTAssertEqual(controller.remainingText, "01:40")
    }
}
