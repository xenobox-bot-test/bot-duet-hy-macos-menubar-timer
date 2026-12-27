import XCTest
@testable import PomodoroCore

final class RemainingTimeFormatterTests: XCTestCase {
    func testMinutesAreRoundedUp() {
        for (remaining, minutes) in [(1500.0, 25), (1499, 25), (1440, 24), (60, 1), (0.2, 1), (0, 0), (-3, 0)] {
            XCTAssertEqual(RemainingTimeFormatter.minutes(from: remaining), minutes)
        }
    }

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

    func testSpokenTimeRoundsLikeTheDisplayedTime() {
        let english = Locale(identifier: "en_US")
        XCTAssertEqual(RemainingTimeFormatter.spokenString(from: 1500, locale: english), "25 minutes")
        XCTAssertEqual(RemainingTimeFormatter.spokenString(from: 60.2, locale: english), "1 minute, 1 second")
        XCTAssertEqual(RemainingTimeFormatter.spokenString(from: 0, locale: english), "0 seconds")
        let korean = Locale(identifier: "ko_KR")
        XCTAssertEqual(RemainingTimeFormatter.spokenString(from: 5400, locale: korean), "90분")
    }
}
