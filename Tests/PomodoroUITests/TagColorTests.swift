import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class TagColorTests: XCTestCase {
    private let date = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func colored(_ title: String) -> [String] {
        let text = TagColor.marked(title)
        XCTAssertEqual(String(text.characters), title)
        return text.runs.filter { $0.swiftUI.backgroundColor != nil }.map { String(text[$0.range].characters) }
    }

    func testOnlyTheTagIsColored() {
        XCTAssertEqual(colored("Write report #work today"), ["#work"])
        XCTAssertEqual(colored("#회의 준비하기"), ["#회의"])
        XCTAssertEqual(colored("Two #first #second"), ["#first"])
        for title in ["Write report", "Fix #42", "Open a.com/#top", ""] { XCTAssertEqual(colored(title), [], title) }
    }

    func testATagKeepsItsColor() throws {
        func index(_ title: String) throws -> Int { TagColor.index(for: try XCTUnwrap(TaskTag(in: title))) }
        XCTAssertEqual(try index("Budget #Work"), try index("Mail #work"))
        XCTAssertEqual(try index("#회의"), try index("#회의".decomposedStringWithCanonicalMapping))
        let used = Set(try ["work", "home", "study", "회의", "개발", "운동", "read", "design", "money", "health"].map { try index("#\($0)") })
        print("[tags] \(used.count) colors for 10 tags")
        XCTAssertGreaterThanOrEqual(used.count, 4)
    }

    func testAColoredTagIsReadAsPartOfTheName() throws {
        let task = TaskItem(title: "Write report #work")
        let data = TrackerData(tasks: [task], sessions: [
            SessionRecord(phase: .focus, duration: 1500, endedAt: date, taskID: task.id)
        ])
        let items = TaskFocus.breakdown(of: data, days: 1, endingAt: date)
        let view = TaskFocusList(items: items).frame(width: 268)
        XCTAssertTrue(AccessibilityReader.read("colored tag", view).contains { $0.contains("Write report #work") })
        assertShows(try ScreenReader.read("colored tag", view), ["Write report", "work"])
    }
}
