@testable import PomodoroCore
import XCTest

final class TagCompletionTests: XCTestCase {
    private let tasks = [
        "Write #work", "Mail #Work", "Read #book", "Paint #art", "Walk", "Plan #workshop", "회의록 #회사"
    ].map { TaskItem(title: $0) }

    private func names(_ text: String) -> [String] { TagCompletion.names(finishing: text, in: tasks) }

    func testTagsThatBeginWithTheTypedLettersAreOffered() {
        XCTAssertEqual(names("Call #w"), ["work", "workshop"])
        XCTAssertEqual(names("Call #WORK"), ["workshop"])
        XCTAssertEqual(names("#b"), ["book"])
        XCTAssertEqual(names("보고서 #회"), ["회사"])
        XCTAssertEqual(names("Call #x"), [])
    }

    func testTheMostUsedTagsAreOfferedAfterTheSign() {
        XCTAssertEqual(names("Call #"), ["work", "art", "book"])
    }

    func testNothingIsOfferedAwayFromATag() {
        XCTAssertEqual(names(""), [])
        XCTAssertEqual(names("Call w"), [])
        XCTAssertEqual(names("Call #w "), [])
        XCTAssertEqual(names("Fix issue#w"), [])
        XCTAssertEqual(names("Call #art #w"), [])
        XCTAssertEqual(TagCompletion.names(finishing: "Call #w", in: []), [])
    }

    func testTheTypedPartIsReplaced() {
        XCTAssertEqual(TagCompletion.finish("Call bank #w", with: "work"), "Call bank #work ")
        XCTAssertEqual(TagCompletion.finish("#", with: "work"), "#work ")
        XCTAssertEqual(TagCompletion.finish("Call", with: "work"), "Call")
    }
}
