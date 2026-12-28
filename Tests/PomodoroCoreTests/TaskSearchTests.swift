import XCTest
@testable import PomodoroCore

final class TaskSearchTests: XCTestCase {
    private let tasks = ["Write report", "Read résumé", "주간 보고서 쓰기", "Report bugs"].map { TaskItem(title: $0) }

    private func titles(_ query: String) -> [String] {
        TaskSearch.tasks(tasks, matching: query).map(\.title)
    }

    func testEveryWordHasToMatchInAnyOrderAndCase() {
        XCTAssertEqual(titles("report"), ["Write report", "Report bugs"])
        XCTAssertEqual(titles("  REP wri "), ["Write report"])
        XCTAssertEqual(titles("resume"), ["Read résumé"])
        XCTAssertEqual(titles("보고 주간"), ["주간 보고서 쓰기"])
        XCTAssertEqual(titles("budget"), [])
    }

    func testNotesAreSearchedToo() {
        var task = TaskItem(title: "Pay rent")
        task.note = "Ask Mina about the deposit"
        XCTAssertEqual(TaskSearch.tasks(tasks + [task], matching: "mina rent").map(\.title), ["Pay rent"])
    }

    func testAnEmptyQueryKeepsEveryTask() {
        XCTAssertEqual(titles("").count, 4)
        XCTAssertEqual(titles("  \n").count, 4)
    }
}
