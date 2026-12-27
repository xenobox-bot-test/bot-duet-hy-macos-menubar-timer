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

    func testOtherAddressesAndPlainTitlesHaveNoLink() {
        for title in ["Write report", "Part 1.2", "Mail team@example.com", "Open file:///etc/hosts", "See ftp://example.com/a"] {
            XCTAssertNil(TaskLink.url(in: title), title)
        }
    }
}
