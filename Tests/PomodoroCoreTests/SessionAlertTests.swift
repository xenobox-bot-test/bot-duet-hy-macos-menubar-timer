import XCTest
@testable import PomodoroCore

final class SessionAlertTests: XCTestCase {
    func testFocusEndAnnouncesTheRightBreak() {
        let short = SessionAlert(completed: .focus, next: .shortBreak, taskTitle: "Write tests")
        XCTAssertEqual(short.title, "Focus session done")
        XCTAssertEqual(short.body, "Time for a short break.")
        XCTAssertEqual(SessionAlert(completed: .focus, next: .longBreak).body, "Time for a long break.")
    }

    func testBreakEndNamesTheActiveTask() {
        let named = SessionAlert(completed: .longBreak, next: .focus, taskTitle: "Write tests")
        XCTAssertEqual(named.title, "Break is over")
        XCTAssertEqual(named.body, "Ready to focus on Write tests?")
        XCTAssertEqual(SessionAlert(completed: .shortBreak, next: .focus).body, "Ready to focus?")
    }
}
