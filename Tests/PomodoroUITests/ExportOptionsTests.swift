import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class ExportOptionsTests: XCTestCase {
    private func korean() throws -> Strings {
        let resources = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/ko.lproj")
        return Strings(bundle: try XCTUnwrap(Bundle(url: resources)))
    }

    func testEachPeriodAndFormatIsOfferedAndTheFirstIsChosen() throws {
        let languages: [(Strings, [String], [String], [String])] = [
            (.main, ["Period", "Format"], ["All sessions", "Last 7 days", "Last 30 days"], ["Spreadsheet (CSV)", "Calendar (ICS)"]),
            (try korean(), ["기간", "형식"], ["전체 기록", "최근 7일", "최근 30일"], ["표 (CSV)", "캘린더 (ICS)"])
        ]
        for (strings, labels, periods, formats) in languages {
            let options = ExportOptions(strings: strings)
            XCTAssertEqual(options.periods.itemTitles, periods)
            XCTAssertEqual(options.formats.itemTitles, formats)
            XCTAssertEqual([options.periods, options.formats].map { $0.accessibilityLabel() }, labels)
            XCTAssertEqual(options.period, .all)
            XCTAssertEqual(options.format, .csv)
            options.periods.selectItem(at: 1)
            XCTAssertEqual(options.period, .last7Days)
            options.periods.selectItem(at: 2)
            XCTAssertEqual(options.period, .last30Days)
            XCTAssertGreaterThan(options.view.frame.width, options.formats.fittingSize.width)
            XCTAssertGreaterThan(options.view.frame.height, options.formats.fittingSize.height + options.periods.fittingSize.height)
        }
    }

    func testChoosingAFormatIsReported() {
        let options = ExportOptions(strings: .main)
        var chosen: [ExportFormat] = []
        options.onFormatChange = { chosen.append($0) }
        for index in [1, 0] {
            options.formats.selectItem(at: index)
            XCTAssertTrue(options.formats.sendAction(options.formats.action, to: options.formats.target))
        }
        XCTAssertEqual(chosen, [.calendar, .csv])
    }
}
