import XCTest
@testable import PomodoroCore

final class PomodoroTimerTests: XCTestCase {
    private let origin = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let configuration = TimerConfiguration(
        focusDuration: 100,
        shortBreakDuration: 20,
        longBreakDuration: 60,
        focusesPerLongBreak: 2
    )

    private func at(_ seconds: TimeInterval) -> Date {
        origin.addingTimeInterval(seconds)
    }

    private func makeTimer() -> PomodoroTimer {
        PomodoroTimer(configuration: configuration)
    }

    private func finishPhase(_ timer: inout PomodoroTimer, from seconds: TimeInterval) -> TimeInterval {
        timer.start(at: at(seconds))
        let end = seconds + timer.remaining(at: at(seconds))
        XCTAssertNotNil(timer.tick(at: at(end)))
        return end
    }

    func testThePhaseAfterThisOneIsKnownBeforeItEnds() {
        var timer = makeTimer()
        var end: TimeInterval = 0
        for expected in [SessionPhase.shortBreak, .focus, .longBreak, .focus, .shortBreak] {
            XCTAssertEqual(timer.phaseAfterCompletion, expected)
            end = finishPhase(&timer, from: end)
            XCTAssertEqual(timer.phase, expected)
        }
    }

    func testABreakCanBecomeLongOrShortAndKeepsTheTimeAlreadyRested() throws {
        var timer = makeTimer()
        XCTAssertNil(timer.switchedBreak(at: origin))
        let end = finishPhase(&timer, from: 0)
        let waiting = try XCTUnwrap(timer.switchedBreak(at: at(end)))
        XCTAssertEqual([waiting.phase, timer.phase], [.longBreak, .shortBreak])
        XCTAssertEqual(waiting.remaining(at: at(end)), 60)
        XCTAssertEqual(waiting.switchedBreak(at: at(end)), timer)
        timer.start(at: at(end))
        var long = try XCTUnwrap(timer.switchedBreak(at: at(end + 5)))
        XCTAssertEqual(long.endsAt, at(end + 60))
        XCTAssertEqual(long.switchedBreak(at: at(end + 5)), timer)
        XCTAssertNil(long.switchedBreak(at: at(end + 20)))
        XCTAssertNil(timer.switchedBreak(at: at(end + 20)))
        long.pause(at: at(end + 10))
        XCTAssertEqual(long.switchedBreak(at: at(end + 30))?.status, .paused(remaining: 10))
        long.start(at: at(end + 30))
        XCTAssertEqual(long.tick(at: at(end + 80))?.duration, 60)
        XCTAssertEqual(long.phase, .focus)
        XCTAssertEqual(long.completedFocusesInCycle, 0)
    }

    func testStandardConfiguration() {
        let timer = PomodoroTimer()
        XCTAssertEqual(timer.phase, .focus)
        XCTAssertEqual(timer.status, .idle)
        XCTAssertEqual(timer.remaining(at: origin), 1500)
        XCTAssertEqual(TimerConfiguration.standard.duration(of: .shortBreak), 300)
        XCTAssertEqual(TimerConfiguration.standard.duration(of: .longBreak), 900)
    }

    func testConfigurationClampsInvalidValues() {
        let clamped = TimerConfiguration(
            focusDuration: 0,
            shortBreakDuration: -5,
            longBreakDuration: 0,
            focusesPerLongBreak: 0
        )
        XCTAssertEqual(clamped.focusDuration, 1)
        XCTAssertEqual(clamped.shortBreakDuration, 1)
        XCTAssertEqual(clamped.longBreakDuration, 1)
        XCTAssertEqual(clamped.focusesPerLongBreak, 1)
    }

    func testStartCountsDown() {
        var timer = makeTimer()
        timer.start(at: origin)
        XCTAssertTrue(timer.isRunning)
        XCTAssertEqual(timer.remaining(at: at(40)), 60)
    }

    func testStartWhileRunningKeepsEndDate() {
        var timer = makeTimer()
        timer.start(at: origin)
        timer.start(at: at(30))
        XCTAssertEqual(timer.status, .running(endsAt: at(100)))
    }

    func testPauseFreezesRemainingAndStartResumes() {
        var timer = makeTimer()
        timer.start(at: origin)
        XCTAssertNil(timer.pause(at: at(30)))
        XCTAssertEqual(timer.remaining(at: at(500)), 70)
        timer.start(at: at(500))
        XCTAssertEqual(timer.status, .running(endsAt: at(570)))
    }

    func testPauseWhileIdleDoesNothing() {
        var timer = makeTimer()
        XCTAssertNil(timer.pause(at: origin))
        XCTAssertEqual(timer.status, .idle)
    }

    func testPauseAfterEndCompletesPhase() {
        var timer = makeTimer()
        timer.start(at: origin)
        XCTAssertEqual(timer.pause(at: at(101))?.phase, .focus)
        XCTAssertEqual(timer.phase, .shortBreak)
    }

    func testTickBeforeEndDoesNotComplete() {
        var timer = makeTimer()
        timer.start(at: origin)
        XCTAssertNil(timer.tick(at: at(99.9)))
        XCTAssertEqual(timer.phase, .focus)
    }

    func testTickAtExactEndCompletesFocus() {
        var timer = makeTimer()
        timer.start(at: origin)
        XCTAssertEqual(
            timer.tick(at: at(100)),
            PomodoroTimer.Completion(phase: .focus, duration: 100, endedAt: at(100))
        )
        XCTAssertEqual(timer.phase, .shortBreak)
        XCTAssertEqual(timer.status, .idle)
        XCTAssertEqual(timer.completedFocusesInCycle, 1)
        XCTAssertNil(timer.tick(at: at(101)))
    }

    func testLongBreakFollowsConfiguredFocusCountAndRestartsCycle() {
        var timer = makeTimer()
        var clock = finishPhase(&timer, from: 0)
        XCTAssertEqual(timer.phase, .shortBreak)
        clock = finishPhase(&timer, from: clock)
        XCTAssertEqual(timer.phase, .focus)
        clock = finishPhase(&timer, from: clock)
        XCTAssertEqual(timer.phase, .longBreak)
        clock = finishPhase(&timer, from: clock)
        XCTAssertEqual(timer.phase, .focus)
        XCTAssertEqual(timer.completedFocusesInCycle, 0)
        XCTAssertEqual(clock, 280)
    }

    func testSkippedFocusIsNotCounted() {
        var timer = makeTimer()
        timer.start(at: origin)
        XCTAssertNil(timer.skip(at: at(50)))
        XCTAssertEqual(timer.phase, .shortBreak)
        XCTAssertEqual(timer.status, .idle)
        XCTAssertEqual(timer.completedFocusesInCycle, 0)
    }

    func testSkipBreakReturnsToFocus() {
        var timer = makeTimer()
        timer.skip(at: origin)
        timer.skip(at: origin)
        XCTAssertEqual(timer.phase, .focus)
    }

    func testResetPhaseRestoresFullDuration() {
        var timer = makeTimer()
        timer.start(at: origin)
        timer.resetPhase()
        XCTAssertEqual(timer.status, .idle)
        XCTAssertEqual(timer.remaining(at: at(50)), 100)
    }

    func testResetCycleReturnsToFirstFocus() {
        var timer = makeTimer()
        _ = finishPhase(&timer, from: 0)
        timer.resetCycle()
        XCTAssertEqual(timer, makeTimer())
    }
}
