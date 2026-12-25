import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class PeriodPickerTests: XCTestCase {
    func testPickerOffersEachPeriodAndStartsWithAll() throws {
        let resources = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/ko.lproj")
        let korean = Strings(bundle: try XCTUnwrap(Bundle(url: resources)))
        let languages: [(Strings, String, [String])] = [
            (.main, "Period", ["All sessions", "Last 7 days", "Last 30 days"]),
            (korean, "기간", ["전체 기록", "최근 7일", "최근 30일"])
        ]
        for (strings, label, titles) in languages {
            let picker = PeriodPicker(strings: strings)
            XCTAssertEqual(picker.button.itemTitles, titles)
            XCTAssertEqual(picker.button.accessibilityLabel(), label)
            XCTAssertEqual(picker.period, .all)
            picker.button.selectItem(at: 1)
            XCTAssertEqual(picker.period, .last7Days)
            picker.button.selectItem(at: 2)
            XCTAssertEqual(picker.period, .last30Days)
            XCTAssertGreaterThan(picker.view.frame.width, picker.button.fittingSize.width)
        }
    }
}
