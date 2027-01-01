import XCTest
@testable import PomodoroCore

final class TaskLinkTests: XCTestCase {
    func testFindsTheFirstWebAddressInATitle() {
        let titles = [
            "Review https://example.com/pull/12, then merge": "https://example.com/pull/12",
            "문서 읽기 (http://example.org/a?b=c)": "http://example.org/a?b=c",
            "Mail team@example.com and see https://example.com": "https://example.com"
        ]
        for (title, address) in titles {
            XCTAssertEqual(TaskLink.url(in: title)?.absoluteString, address, title)
        }
    }

    func testFindsEveryAddressOnce() {
        let note = "Spec https://example.com/spec/\n- [ ] Ask at http://example.org/a?b=c\n- https://example.com/spec/ again\nteam@example.com"
        XCTAssertEqual(TaskLink.urls(in: note).map(\.absoluteString), ["https://example.com/spec/", "http://example.org/a?b=c"])
        XCTAssertEqual(TaskLink.urls(in: "Call 010-1234"), [])
    }

    func testNamesAnAddressWithoutItsScheme() throws {
        let names = [
            "https://example.com/": "example.com",
            "http://example.org/a?b=c": "example.org/a?b=c",
            "https://example.com/" + String(repeating: "a", count: 60): "example.com/" + String(repeating: "a", count: 28) + "…"
        ]
        for (address, name) in names { XCTAssertEqual(TaskLink.name(of: try XCTUnwrap(URL(string: address))), name) }
    }

    func testOtherAddressesAndPlainTitlesHaveNoLink() {
        for title in ["Write report", "Part 1.2", "Mail team@example.com", "Open file:///etc/hosts", "See ftp://example.com/a"] {
            XCTAssertNil(TaskLink.url(in: title), title)
        }
    }
}
