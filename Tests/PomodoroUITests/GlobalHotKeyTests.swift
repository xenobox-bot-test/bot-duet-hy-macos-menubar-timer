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

    private func press() throws {
        var event: EventRef?
        XCTAssertEqual(
            CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event),
            noErr
        )
        XCTAssertEqual(SendEventToEventTarget(try XCTUnwrap(event), GetApplicationEventTarget()), noErr)
    }
}
