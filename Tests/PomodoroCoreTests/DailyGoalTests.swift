import XCTest
@testable import PomodoroCore

@MainActor
final class DailyGoalTests: XCTestCase {
    private let suite = "DailyGoalTests-\(UUID().uuidString)"
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private lazy var goal = DailyGoal(defaults: defaults)

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(
            year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second
        ))!
    }

    private func progress(at now: Date, focusesEndingAt ends: [Date]) -> GoalProgress? {
        let sessions = ends.map { SessionRecord(phase: .focus, duration: 1500, endedAt: $0) }
        return goal.progress(on: DailyStatistics(sessions: sessions, day: now, calendar: calendar))
    }

    func testGoalIsOffUntilItIsSet() {
        XCTAssertEqual(goal.target, 0)
        XCTAssertNil(progress(at: date(25, 12), focusesEndingAt: [date(25, 10)]))
    }

    func testTurningTheGoalOffHidesProgressAndStaysOff() {
        goal.setTarget(4)
        XCTAssertNotNil(progress(at: date(25, 12), focusesEndingAt: []))
        goal.setTarget(0)
        XCTAssertNil(progress(at: date(25, 12), focusesEndingAt: [date(25, 10)]))
        XCTAssertEqual(DailyGoal(defaults: defaults).target, 0)
    }

    func testGoalSurvivesRelaunch() {
        goal.setTarget(6)
        XCTAssertEqual(DailyGoal(defaults: defaults).target, 6)
    }

    func testGoalStaysInRange() {
        goal.setTarget(-3)
        XCTAssertEqual(goal.target, 0)
        goal.setTarget(99)
        XCTAssertEqual(goal.target, 24)
        defaults.set(500, forKey: DailyGoal.key)
        XCTAssertEqual(DailyGoal(defaults: defaults).target, 24)
    }

    func testProgressStartsOverAtMidnight() {
        goal.setTarget(2)
        let ends = [date(24, 23, 30), date(24, 23, 59, 59), date(25, 0)]
        XCTAssertEqual(progress(at: date(24, 23, 59, 59), focusesEndingAt: ends)?.completed, 2)
        XCTAssertEqual(progress(at: date(24, 23, 59, 59), focusesEndingAt: ends)?.isReached, true)
        XCTAssertEqual(progress(at: date(25, 0), focusesEndingAt: ends)?.completed, 1)
        XCTAssertEqual(progress(at: date(25, 0), focusesEndingAt: ends)?.isReached, false)
    }

    func testBreaksDoNotCountTowardsTheGoal() {
        goal.setTarget(2)
        let sessions = [SessionPhase.focus, .shortBreak, .longBreak].map {
            SessionRecord(phase: $0, duration: 300, endedAt: date(25, 10))
        }
        let today = DailyStatistics(sessions: sessions, day: date(25, 12), calendar: calendar)
        XCTAssertEqual(goal.progress(on: today), GoalProgress(completed: 1, target: 2))
    }

    func testPassingTheGoalKeepsCountingWithAFullBar() throws {
        let below = try XCTUnwrap(GoalProgress(completed: 3, target: 4))
        XCTAssertEqual(below.fraction, 0.75)
        XCTAssertFalse(below.isReached)
        let exact = try XCTUnwrap(GoalProgress(completed: 4, target: 4))
        XCTAssertEqual(exact.fraction, 1)
        XCTAssertTrue(exact.isReached)
        let past = try XCTUnwrap(GoalProgress(completed: 9, target: 4))
        XCTAssertEqual(past.fraction, 1)
        XCTAssertTrue(past.isReached)
        XCTAssertEqual(past.summary(), "9 of 4 sessions")
    }
}
