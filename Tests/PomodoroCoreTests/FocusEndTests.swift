import XCTest
@testable import PomodoroCore

@MainActor
final class FocusEndTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func time(_ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: hour, minute: minute, second: second))!
    }

    private func makeController() -> TimerController {
        TimerController(timeSource: TimeSource(
            date: { [unowned self] in self.date },
            uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
        ))
    }

    func testOffersTheNextHalfHoursAtLeastTenMinutesAway() {
        let early = FocusEnd.choices(after: time(14, 5, 30), calendar: calendar)
        XCTAssertEqual(early.map(\.time), [time(14, 30), time(15, 0), time(15, 30), time(16, 0)])
        XCTAssertEqual(early.map(\.minutes), [25, 55, 85, 115])
        let onTheLimit = FocusEnd.choices(after: time(14, 20), calendar: calendar)
        XCTAssertEqual(onTheLimit.first, FocusEnd(time: time(14, 30), minutes: 10))
        let late = FocusEnd.choices(after: time(14, 50, 1), calendar: calendar)
        XCTAssertEqual(late.map(\.time), [time(15, 30), time(16, 0), time(16, 30), time(17, 0)])
        XCTAssertEqual(FocusEnd.choices(after: time(23, 45), calendar: calendar).first?.minutes, 15)
    }

    func testFocusEndsAtThePickedTimeAndTheNextOneHasItsUsualLength() {
        let controller = makeController()
        var completions: [PomodoroTimer.Completion] = []
        var started: [SessionPhase] = []
        controller.onCompletion = { completions.append($0) }
        controller.onPhaseStart = { started.append($0) }
        let end = date + 40 * 60
        controller.startFocus(until: end)
        XCTAssertEqual(controller.timer.status, .running(endsAt: end))
        XCTAssertEqual(controller.minutesLeft, 40)
        XCTAssertEqual(started, [.focus])
        date = end
        controller.refresh()
        XCTAssertEqual(completions, [PomodoroTimer.Completion(phase: .focus, duration: 2400, endedAt: end)])
        controller.skip()
        XCTAssertEqual(controller.timer.remaining(at: date), 1500)
    }

    func testResettingGoesBackToTheUsualLength() {
        let controller = makeController()
        controller.startFocus(until: date + 40 * 60)
        controller.resetPhase()
        XCTAssertEqual(controller.timer.remaining(at: date), 1500)
    }

    func testPastAndFarTimesAndRunningPhasesAreLeftAlone() {
        let controller = makeController()
        for minutes in [-5.0, 0, 0.5, 181] {
            controller.startFocus(until: date + minutes * 60)
            XCTAssertEqual(controller.timer.status, .idle, "\(minutes)")
        }
        controller.toggle()
        controller.startFocus(until: date + 40 * 60)
        XCTAssertEqual(controller.timer.status, .running(endsAt: date + 1500))
        controller.skip()
        controller.startFocus(until: date + 40 * 60)
        XCTAssertEqual(controller.timer.phase, .shortBreak)
        XCTAssertEqual(controller.timer.status, .idle)
    }
}
