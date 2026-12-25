import XCTest
@testable import PomodoroCore

@MainActor
final class AlertSoundTests: XCTestCase {
    private let suite = "AlertSoundTests-\(UUID().uuidString)"
    private lazy var defaults = UserDefaults(suiteName: suite)!

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    func testSettingsWithoutTheValueKeepPlayingTheSound() {
        XCTAssertTrue(AppPreferences(defaults: defaults).playsAlertSound)
        defaults.set("icon", forKey: AppPreferences.menuBarContentKey)
        XCTAssertTrue(AppPreferences(defaults: defaults).playsAlertSound)
        XCTAssertEqual(AppPreferences(defaults: defaults).menuBarContent, .icon)
    }

    func testChoiceSurvivesRelaunch() {
        for playsSound in [false, true] {
            AppPreferences(defaults: defaults).setPlaysAlertSound(playsSound)
            XCTAssertEqual(AppPreferences(defaults: defaults).playsAlertSound, playsSound)
        }
    }
}
