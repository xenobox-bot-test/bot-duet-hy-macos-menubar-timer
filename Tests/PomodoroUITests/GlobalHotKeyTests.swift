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

    func testEachShortcutRunsOnlyItsOwnAction() throws {
        var pressed: [Int] = []
        let hotKeys = [kVK_ANSI_P, kVK_ANSI_N].map { key in
            GlobalHotKey(keyCode: key, modifiers: controlKey | optionKey | cmdKey) { pressed.append(key) }
        }
        XCTAssertEqual(hotKeys.map(\.isRegistered), [true, true])
        for key in [kVK_ANSI_P, kVK_ANSI_N, kVK_ANSI_P] { XCTAssertEqual(try send(key), noErr) }
        XCTAssertEqual(pressed, [kVK_ANSI_P, kVK_ANSI_N, kVK_ANSI_P])
        XCTAssertEqual(try send(kVK_ANSI_K), OSStatus(eventNotHandledErr))
    }

    func testTheSameKeyWithOtherModifiersIsAnotherShortcut() throws {
        var pressed: [String] = []
        let hotKeys = [
            GlobalHotKey(keyCode: kVK_ANSI_P, modifiers: controlKey | optionKey) { pressed.append("option") },
            GlobalHotKey(keyCode: kVK_ANSI_P, modifiers: controlKey | shiftKey) { pressed.append("shift") }
        ]
        XCTAssertEqual(hotKeys.map(\.isRegistered), [true, true])
        XCTAssertEqual(try send(kVK_ANSI_P, controlKey | shiftKey), noErr)
        XCTAssertEqual(try send(kVK_ANSI_P, controlKey | optionKey), noErr)
        XCTAssertEqual(pressed, ["shift", "option"])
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

    private func send(_ key: Int = kVK_ANSI_P, _ modifiers: Int = controlKey | optionKey | cmdKey) throws -> OSStatus {
        var event: EventRef?
        XCTAssertEqual(
            CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event),
            noErr
        )
        var id = EventHotKeyID(signature: GlobalHotKey.signature, id: GlobalHotKey.id(keyCode: key, modifiers: modifiers))
        XCTAssertEqual(
            SetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                MemoryLayout<EventHotKeyID>.size,
                &id
            ),
            noErr
        )
        return SendEventToEventTarget(try XCTUnwrap(event), GetApplicationEventTarget())
    }
}
