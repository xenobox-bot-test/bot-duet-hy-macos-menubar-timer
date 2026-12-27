import XCTest
@testable import PomodoroCore

final class SessionSearchTests: XCTestCase {
    private let report = TaskItem(title: "Write report")
    private let garden = TaskItem(title: "정원 가꾸기")

    private func session(_ task: TaskItem?, _ note: String? = nil, _ phase: SessionPhase = .focus) -> SessionRecord {
        SessionRecord(
            phase: phase,
            duration: 1500,
            endedAt: Date(timeIntervalSinceReferenceDate: 800_000_000),
            taskID: task?.id,
            note: note
        )
    }

    private lazy var data = TrackerData(tasks: [report, garden], sessions: [
        session(report),
        session(report, "Budget numbers"),
        session(garden, "Résumé for the report"),
        session(nil, "토마토 심음"),
        session(nil),
        session(nil, nil, .shortBreak),
        SessionRecord(phase: .focus, duration: 600, endedAt: .now, taskID: UUID(), note: "Old budget")
    ])

    private func found(_ query: String) -> [Int]? {
        SessionSearch(query, in: data)?.indices
    }

    func testFindsByTaskNameAndNote() {
        XCTAssertEqual(found("REPORT"), [0, 1, 2])
        XCTAssertEqual(found("budget"), [1, 6])
        XCTAssertEqual(found("resume"), [2])
        XCTAssertEqual(found("토마토"), [3])
        XCTAssertEqual(found("holiday"), [])
    }

    func testEveryWordHasToBeInTheTaskOrTheNote() {
        XCTAssertEqual(found(" numbers  wri "), [1])
        XCTAssertEqual(found("정원 report"), [2])
        XCTAssertEqual(found("budget tomato"), [])
    }

    func testAnEmptyQueryIsNoSearch() {
        XCTAssertNil(found(""))
        XCTAssertNil(found("  "))
    }

    func testAddsUpWhatWasFound() {
        XCTAssertEqual(SessionSearch("budget", in: data)?.summary(), "2 sessions, 35 min")
        XCTAssertEqual(SessionSearch("holiday", in: data)?.summary(), "0 sessions, 0 min")
    }
}
