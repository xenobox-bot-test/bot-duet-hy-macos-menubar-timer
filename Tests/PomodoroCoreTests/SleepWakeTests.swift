import XCTest
@testable import PomodoroCore

@MainActor
final class SleepWakeTests: XCTestCase {
    private final class FakeMac {
        var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var uptime: TimeInterval = 0

        func pass(_ seconds: TimeInterval) {
            date += seconds
            uptime += seconds
        }

        func moveWallClock(by seconds: TimeInterval) {
            date += seconds
        }
    }

    private func makeController(_ mac: FakeMac) -> TimerController {
        TimerController(timeSource: TimeSource(date: { mac.date }, uptime: { mac.uptime }))
    }

    func testShortSleepIsSubtractedFromRemainingTime() {
        let mac = FakeMac()
        let controller = makeController(mac)
        controller.toggle()
        mac.pass(60)
        controller.refresh()
        mac.pass(600)
        controller.refresh()
        XCTAssertEqual(controller.remainingText, "14:00")
        XCTAssertNil(controller.lastCompletion)
    }

    func testPhaseThatEndedDuringSleepIsRecordedAtItsRealEndOnce() {
        let mac = FakeMac()
        let controller = makeController(mac)
        let start = mac.date
        var completions: [PomodoroTimer.Completion] = []
        controller.onCompletion = { completions.append($0) }
        controller.toggle()
        mac.pass(8 * 3600)
        controller.refresh()
        controller.refresh()
        XCTAssertEqual(
            completions,
            [PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: start + 1500)]
        )
        XCTAssertEqual(controller.timer.phase, .shortBreak)
        XCTAssertEqual(controller.timer.status, .idle)
    }

    func testPausedTimerIgnoresSleep() {
        let mac = FakeMac()
        let controller = makeController(mac)
        controller.toggle()
        mac.pass(300)
        controller.toggle()
        mac.pass(8 * 3600)
        controller.refresh()
        XCTAssertEqual(controller.remainingText, "20:00")
    }

    func testWallClockChangesDoNotAffectRemainingTime() {
        for change in [-3600.0, 3600] {
            let mac = FakeMac()
            let controller = makeController(mac)
            controller.toggle()
            mac.pass(300)
            controller.refresh()
            mac.moveWallClock(by: change)
            mac.pass(60)
            controller.refresh()
            XCTAssertEqual(controller.remainingText, "19:00")
            XCTAssertNil(controller.lastCompletion)
        }
    }

    func testClockChangeDuringSleepStillCompletesPhase() {
        let mac = FakeMac()
        let controller = makeController(mac)
        controller.toggle()
        mac.pass(2000)
        mac.moveWallClock(by: -3600)
        controller.refresh()
        XCTAssertEqual(controller.lastCompletion?.endedAt, mac.date - 500)
    }

    func testWeekOfHalfSecondTicksDoesNotDrift() {
        let mac = FakeMac()
        let controller = makeController(mac)
        var focusTime: TimeInterval = 0
        var completed = 0
        controller.onCompletion = {
            completed += 1
            if $0.phase == .focus { focusTime += $0.duration }
        }
        let cycles = 77
        for _ in 0..<(cycles * 7800 * 2) {
            if !controller.timer.isRunning { controller.toggle() }
            mac.pass(0.5)
            controller.refresh()
        }
        XCTAssertEqual(completed, cycles * 8)
        XCTAssertEqual(focusTime, TimeInterval(cycles * 4 * 1500))
        XCTAssertEqual(controller.timer.phase, .focus)
        XCTAssertEqual(controller.timer.completedFocusesInCycle, 0)
    }

    func testSystemUptimeAdvances() async throws {
        let source = TimeSource.system()
        let first = source.uptime()
        try await Task.sleep(for: .milliseconds(20))
        XCTAssertGreaterThanOrEqual(source.uptime() - first, 0.02)
    }
}
