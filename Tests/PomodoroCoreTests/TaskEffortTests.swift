import XCTest
@testable import PomodoroCore

final class TaskEffortTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let id = UUID()

    private func effort(_ sessions: [SessionRecord]) -> TaskEffort? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return TaskEffort(of: id, in: sessions, now: now, calendar: calendar)
    }

    private func focus(_ minutes: Double, daysAgo days: Double = 0, on task: UUID?, phase: SessionPhase = .focus) -> SessionRecord {
        SessionRecord(
            phase: phase,
            duration: minutes * 60,
            endedAt: now - days * 86400,
            taskID: task,
            timeZoneIdentifier: "UTC"
        )
    }

    func testAddsOnlyTheFocusOfTheTask() {
        let result = effort([
            focus(25, daysAgo: 2, on: id),
            focus(50, daysAgo: 1, on: id),
            focus(25, on: UUID()),
            focus(25, on: nil),
            focus(5, on: id, phase: .shortBreak),
            focus(30, on: id)
        ])
        XCTAssertEqual(result?.today, 30 * 60)
        XCTAssertEqual(result?.total, 105 * 60)
        XCTAssertEqual(result?.text(), "This task: 30 min today, 1 h 45 min in total")
        XCTAssertEqual(result?.finishText(), "It took 1 h 45 min of focus")
    }

    func testSaysOnlyWhatIsThere() {
        XCTAssertEqual(effort([focus(25, on: id)])?.text(), "This task: 25 min of focus today")
        XCTAssertEqual(effort([focus(120, daysAgo: 1, on: id)])?.text(), "This task: 2 h of focus in total")
        XCTAssertNil(effort([]))
        XCTAssertNil(effort([focus(0.5, on: id)]))
    }
}
