import XCTest
@testable import PomodoroCore

final class FocusForecastTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func task(_ estimate: Int?, done completed: Int = 0, isDone: Bool = false) -> TaskItem {
        TaskItem(title: "Write report", isDone: isDone, completedFocuses: completed, estimatedFocuses: estimate)
    }

    private func forecast(_ tasks: [TaskItem], _ timer: PomodoroTimer = PomodoroTimer(), focusOn id: UUID? = nil) -> FocusForecast? {
        var data = TrackerData(tasks: tasks)
        data.focusTaskID = id
        return FocusForecast(data: data, timer: timer, now: now)
    }

    func testAddsWhatIsLeftOfOpenTasksAndTheBreaksBetween() {
        let result = forecast([task(3, done: 1), task(1), task(2, done: 5), task(nil, done: 1), task(4, isDone: true)])
        XCTAssertEqual(result?.focusesLeft, 3)
        XCTAssertEqual(result?.timeLeft, 3 * 1500 + 2 * 300)
    }

    func testNothingWithoutEstimatesLeft() {
        XCTAssertNil(forecast([]))
        XCTAssertNil(forecast([task(nil), task(2, done: 2)]))
    }

    func testLongBreakComesAfterTheFourthFocus() {
        XCTAssertEqual(forecast([task(6)])?.timeLeft, 6 * 1500 + 4 * 300 + 900)
    }

    func testRunningFocusOnACountedTaskIsPartOfTheRest() {
        let mine = task(2)
        var timer = PomodoroTimer()
        timer.start(at: now - 600)
        XCTAssertEqual(forecast([mine], timer, focusOn: mine.id)?.timeLeft, 900 + 300 + 1500)
    }

    func testRunningFocusOnAnotherTaskComesFirst() {
        var timer = PomodoroTimer()
        timer.start(at: now - 600)
        let other = task(nil)
        for id in [other.id, nil] {
            let result = forecast([task(1), other], timer, focusOn: id)
            XCTAssertEqual(result?.focusesLeft, 1)
            XCTAssertEqual(result?.timeLeft, 900 + 300 + 1500)
        }
    }

    func testBreakThatIsWaitingOrRunningComesFirst() {
        var timer = PomodoroTimer()
        timer.skip(at: now)
        XCTAssertEqual(forecast([task(1)], timer)?.timeLeft, 300 + 1500)
        timer.start(at: now - 100)
        XCTAssertEqual(forecast([task(1)], timer)?.timeLeft, 200 + 1500)
    }

    func testTextGivesTheTimeTodayAndTheLengthAfterMidnight() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let locale = Locale(identifier: "en_GB")
        func text(_ estimate: Int) -> String? {
            forecast([task(estimate)])?.text(at: now, locale: locale, timeZone: zone)
        }
        XCTAssertEqual(text(1), "1 session left, done around 6:38")
        XCTAssertEqual(text(2), "2 sessions left, done around 7:08")
        let late = now + 17 * 3600
        let night = FocusForecast(data: TrackerData(tasks: [task(2)]), timer: PomodoroTimer(), now: late)
        XCTAssertEqual(night?.text(at: late, locale: locale, timeZone: zone), "2 sessions left, about 55 min")
    }

    private func goalTime(_ completed: Int, of target: Int, _ timer: PomodoroTimer = PomodoroTimer()) throws -> TimeInterval? {
        let progress = try XCTUnwrap(GoalProgress(completed: completed, target: target))
        let zone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        return FocusForecast.goalTime(for: progress, after: timer, now: now, timeZone: zone)?.timeIntervalSince(now)
    }

    func testGoalTimeAddsTheFocusesLeftAndTheirBreaks() throws {
        XCTAssertEqual(try goalTime(1, of: 3), 1500 + 300 + 1500)
        XCTAssertEqual(try goalTime(0, of: 5), 5 * 1500 + 3 * 300 + 900)
        var timer = PomodoroTimer()
        timer.start(at: now - 600)
        XCTAssertEqual(try goalTime(1, of: 2, timer), 900)
    }

    func testNoGoalTimeWhenReachedOrAfterMidnight() throws {
        XCTAssertNil(try goalTime(2, of: 2))
        XCTAssertNil(try goalTime(3, of: 2))
        XCTAssertNotNil(try goalTime(0, of: 20))
        XCTAssertNil(try goalTime(0, of: 24, PomodoroTimer(configuration: TimerConfiguration(
            focusDuration: 3600,
            shortBreakDuration: 300,
            longBreakDuration: 900,
            focusesPerLongBreak: 4
        ))))
    }
}
