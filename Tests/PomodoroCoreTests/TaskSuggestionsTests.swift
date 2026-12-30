import Foundation
@testable import PomodoroCore
import XCTest

final class TaskSuggestionsTests: XCTestCase {
    private func done(_ title: String, hoursAgo: Double? = nil) -> TaskItem {
        TaskItem(
            title: title,
            isDone: true,
            doneAt: hoursAgo.map { Date(timeIntervalSinceReferenceDate: 800_000_000 - $0 * 3600) }
        )
    }

    private func titles(_ text: String, _ tasks: [TaskItem]) -> [String] {
        TaskSuggestions.finished(matching: text, in: tasks).map(\.title)
    }

    func testNewestFinishedTasksComeFirstAndOnlyThree() {
        let tasks = [
            done("Report for May", hoursAgo: 40), done("Old report"), done("Weekly report", hoursAgo: 3),
            done("Report for April", hoursAgo: 90), done("Call Mina", hoursAgo: 1)
        ]
        XCTAssertEqual(titles("repo", tasks), ["Weekly report", "Report for May", "Report for April"])
        XCTAssertEqual(titles("report old", tasks), ["Old report"])
        XCTAssertEqual(titles("  ", tasks), [])
        XCTAssertEqual(titles("r", tasks), [])
        XCTAssertEqual(titles("milk", tasks), [])
    }

    func testKoreanTitles() {
        XCTAssertEqual(titles("보고", [done("주간 보고서 쓰기", hoursAgo: 1), done("장보기", hoursAgo: 2)]), ["주간 보고서 쓰기"])
    }

    func testSameTitleIsOfferedOnce() {
        let newest = done("weekly report", hoursAgo: 1)
        let found = TaskSuggestions.finished(matching: "week", in: [done("Weekly report", hoursAgo: 30), newest])
        XCTAssertEqual(found.map(\.id), [newest.id])
    }

    func testOpenAndRepeatingTasksAreNotOffered() {
        let open = TaskItem(title: "Weekly Report")
        let daily = TaskItem(title: "Stretch", isDone: true, repetition: .everyDay)
        XCTAssertEqual(titles("week", [open, done("Weekly report", hoursAgo: 1)]), [])
        XCTAssertEqual(titles("stretch", [daily, done("Stretch", hoursAgo: 1)]), [])
        XCTAssertEqual(titles("report", [open]), [])
    }
}
