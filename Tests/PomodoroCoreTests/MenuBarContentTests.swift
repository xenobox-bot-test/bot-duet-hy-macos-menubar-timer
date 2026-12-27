import XCTest
@testable import PomodoroCore

@MainActor
final class MenuBarContentTests: XCTestCase {
    private let suite = "MenuBarContentTests-\(UUID().uuidString)"
    private lazy var defaults = UserDefaults(suiteName: suite)!

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    func testIconAndTimeLeftIsTheDefault() {
        XCTAssertEqual(AppPreferences(defaults: defaults).menuBarContent, .timeLeft)
        defaults.set("clock", forKey: AppPreferences.menuBarContentKey)
        XCTAssertEqual(AppPreferences(defaults: defaults).menuBarContent, .timeLeft)
    }

    func testChoiceSurvivesRelaunch() {
        for content in MenuBarContent.allCases {
            AppPreferences(defaults: defaults).setMenuBarContent(content)
            XCTAssertEqual(AppPreferences(defaults: defaults).menuBarContent, content)
        }
    }

    func testTextForEachChoice() {
        XCTAssertNil(MenuBarContent.icon.text(timeLeft: "25:00", minutesLeft: "25 min", taskTitle: "Write report"))
        XCTAssertEqual(MenuBarContent.minutesLeft.text(timeLeft: "25:00", minutesLeft: "25 min", taskTitle: "Write report"), "25 min")
        XCTAssertEqual(MenuBarContent.timeLeft.text(timeLeft: "25:00", minutesLeft: "25 min", taskTitle: "Write report"), "25:00")
        XCTAssertEqual(MenuBarContent.task.text(timeLeft: "25:00", minutesLeft: "25 min", taskTitle: "Write report"), "25:00 Write report")
        XCTAssertEqual(MenuBarContent.task.text(timeLeft: "25:00", minutesLeft: "25 min", taskTitle: nil), "25:00")
    }

    func testLongTitlesAreShortened() {
        let limit = MenuBarContent.longestTitle
        let fitting = String(repeating: "가", count: limit)
        XCTAssertEqual(MenuBarContent.task.text(timeLeft: "25:00", minutesLeft: "25 min", taskTitle: fitting), "25:00 \(fitting)")
        XCTAssertEqual(
            MenuBarContent.task.text(timeLeft: "25:00", minutesLeft: "25 min", taskTitle: fitting + "나"),
            "25:00 " + String(repeating: "가", count: limit - 1) + "…"
        )
        XCTAssertEqual(
            MenuBarContent.task.text(timeLeft: "25:00", minutesLeft: "25 min", taskTitle: "Write the quarterly report"),
            "25:00 Write the quarterly…"
        )
    }
}
