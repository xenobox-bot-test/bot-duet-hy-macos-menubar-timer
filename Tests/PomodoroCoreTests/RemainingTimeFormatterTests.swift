import XCTest
@testable import PomodoroCore

final class RemainingTimeFormatterTests: XCTestCase {
    func testFormatsMinutesAndSeconds() {
        XCTAssertEqual(RemainingTimeFormatter.string(from: 1500), "25:00")
        XCTAssertEqual(RemainingTimeFormatter.string(from: 65), "01:05")
        XCTAssertEqual(RemainingTimeFormatter.string(from: 5400), "90:00")
    }

    func testRoundsPartialSecondsUp() {
        XCTAssertEqual(RemainingTimeFormatter.string(from: 0.2), "00:01")
        XCTAssertEqual(RemainingTimeFormatter.string(from: 59.4), "01:00")
    }

    func testClampsNegativeToZero() {
        XCTAssertEqual(RemainingTimeFormatter.string(from: -3), "00:00")
    }
}
