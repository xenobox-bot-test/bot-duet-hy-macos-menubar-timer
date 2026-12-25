import Carbon.HIToolbox
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class GlobalHotKeyTests: XCTestCase {
    func testPressTogglesTimer() throws {
        let controller = TimerController()
        let hotKey = GlobalHotKey(
            keyCode: kVK_ANSI_P,
            modifiers: controlKey | optionKey | cmdKey,
            action: controller.toggle
        )
        XCTAssertTrue(hotKey.isRegistered)
        try press()
        XCTAssertTrue(controller.timer.isRunning)
        try press()
        XCTAssertFalse(controller.timer.isRunning)
    }

    func testReleasedShortcutDoesNothing() throws {
        let controller = TimerController()
        var hotKey: GlobalHotKey? = GlobalHotKey(
            keyCode: kVK_ANSI_P,
            modifiers: controlKey | optionKey | cmdKey,
            action: controller.toggle
        )
        XCTAssertEqual(hotKey?.isRegistered, true)
        hotKey = nil
        XCTAssertEqual(try send(), OSStatus(eventNotHandledErr))
        XCTAssertFalse(controller.timer.isRunning)
    }

    func testChoiceSurvivesRelaunchAndIsAnnouncedOnce() throws {
        let suite = "GlobalHotKeyTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AppPreferences(defaults: defaults)
        XCTAssertTrue(preferences.usesGlobalShortcut)
        var changes: [Bool] = []
        preferences.onGlobalShortcutChange = { changes.append($0) }
        preferences.setUsesGlobalShortcut(false)
        preferences.setUsesGlobalShortcut(false)
        XCTAssertFalse(AppPreferences(defaults: defaults).usesGlobalShortcut)
        preferences.setUsesGlobalShortcut(true)
        XCTAssertTrue(AppPreferences(defaults: defaults).usesGlobalShortcut)
        XCTAssertEqual(changes, [false, true])
    }

    private func press() throws {
        XCTAssertEqual(try send(), noErr)
    }

    private func send() throws -> OSStatus {
        var event: EventRef?
        XCTAssertEqual(
            CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event),
            noErr
        )
        return SendEventToEventTarget(try XCTUnwrap(event), GetApplicationEventTarget())
    }
}
