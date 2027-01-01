import XCTest
@testable import PomodoroCore

final class BreakTipTests: XCTestCase {
    private func sessions(_ phases: [SessionPhase]) -> [SessionRecord] {
        phases.map { SessionRecord(phase: $0, duration: 300, endedAt: Date(timeIntervalSinceReferenceDate: 800_000_000)) }
    }

    private func tip(_ phase: SessionPhase, _ focuses: Int) -> String {
        BreakTip.text(for: phase, after: sessions(Array(repeating: .focus, count: focuses)))
    }

    func testEveryBreakSuggestsSomethingElseThanTheLast() {
        XCTAssertEqual(tip(.shortBreak, 0), "Look into the distance and stretch")
        for focuses in 0..<12 {
            XCTAssertNotEqual(tip(.shortBreak, focuses), tip(.shortBreak, focuses + 1))
            XCTAssertNotEqual(tip(.longBreak, focuses), tip(.longBreak, focuses + 1))
        }
        XCTAssertEqual(Set((0..<5).map { tip(.shortBreak, $0) }).count, 5)
        XCTAssertEqual(Set((0..<3).map { tip(.longBreak, $0) }).count, 3)
    }

    func testTheSuggestionStaysWhenABreakIsRecorded() {
        XCTAssertEqual(
            BreakTip.text(for: .shortBreak, after: sessions([.focus])),
            BreakTip.text(for: .shortBreak, after: sessions([.focus, .shortBreak]))
        )
    }

    func testALongBreakLeavesTheDesk() {
        XCTAssertEqual(tip(.longBreak, 0), "Take a short walk")
        XCTAssertEqual(tip(.longBreak, 4), "Get some fresh air")
    }
}
