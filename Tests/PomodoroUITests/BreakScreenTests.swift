import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class BreakScreenTests: XCTestCase {
    private let suite = "BreakScreenTests-\(UUID().uuidString)"
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var isOn = true
    private var screens = [CGRect(x: 40, y: 40, width: 300, height: 200), CGRect(x: 360, y: 40, width: 200, height: 200)]
    private lazy var controller = TimerController(timeSource: TimeSource(
        date: { [unowned self] in self.date },
        uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
    ))
    private lazy var breakScreen = BreakScreen(
        controller: controller,
        isOn: { [unowned self] in self.isOn },
        screens: { [unowned self] in self.screens },
        level: .normal
    )

    override func tearDown() async throws {
        isOn = false
        breakScreen.update()
        UserDefaults().removePersistentDomain(forName: suite)
    }

    private func startBreak() {
        controller.skip()
        controller.toggle()
        XCTAssertTrue(controller.timer.phase.isBreak)
        breakScreen.update()
    }

    private func pass(_ seconds: TimeInterval) {
        date += seconds
        controller.refresh()
        breakScreen.update()
    }

    func testCoversEveryScreenOnlyWhileABreakRuns() {
        controller.toggle()
        breakScreen.update()
        XCTAssertTrue(breakScreen.panels.isEmpty)
        controller.skip()
        breakScreen.update()
        XCTAssertTrue(breakScreen.panels.isEmpty)
        controller.toggle()
        breakScreen.update()
        let panels = breakScreen.panels
        XCTAssertEqual(panels.map(\.frame), screens)
        XCTAssertTrue(panels.allSatisfy(\.isVisible))
        XCTAssertTrue(panels.allSatisfy(\.canBecomeKey))
        pass(10)
        XCTAssertTrue(breakScreen.panels.elementsEqual(panels) { $0 === $1 })
        controller.toggle()
        breakScreen.update()
        XCTAssertTrue(breakScreen.panels.isEmpty)
        XCTAssertFalse(panels.contains(where: \.isVisible))
        controller.toggle()
        breakScreen.update()
        XCTAssertEqual(breakScreen.panels.count, 2)
        pass(3600)
        XCTAssertFalse(controller.timer.phase.isBreak)
        XCTAssertTrue(breakScreen.panels.isEmpty)
    }

    func testStaysAwayForTheRestOfABreakOnceHidden() {
        startBreak()
        XCTAssertEqual(breakScreen.panels.count, 2)
        breakScreen.hide()
        XCTAssertTrue(breakScreen.panels.isEmpty)
        XCTAssertTrue(controller.timer.isRunning)
        pass(10)
        XCTAssertTrue(breakScreen.panels.isEmpty)
        controller.skip()
        breakScreen.update()
        startBreak()
        XCTAssertEqual(breakScreen.panels.count, 2)
    }

    func testCoversTheNextBreakEvenWhenFocusWasSkippedAtOnce() {
        startBreak()
        breakScreen.hide()
        controller.skip()
        controller.skip()
        breakScreen.update()
        XCTAssertTrue(breakScreen.panels.isEmpty)
        controller.toggle()
        breakScreen.update()
        XCTAssertEqual(breakScreen.panels.count, 2)
    }

    func testEscapeAndAFirstClickReachTheScreen() throws {
        startBreak()
        let panel = try XCTUnwrap(breakScreen.panels.last)
        XCTAssertTrue(try XCTUnwrap(panel.contentView).acceptsFirstMouse(for: nil))
        panel.keyDown(with: try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
            context: nil, characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53
        )))
        XCTAssertTrue(breakScreen.panels.isEmpty)
        XCTAssertTrue(controller.timer.isRunning)
    }

    func testSkippingEndsTheBreak() {
        startBreak()
        breakScreen.skip()
        XCTAssertTrue(breakScreen.panels.isEmpty)
        XCTAssertEqual(controller.timer.phase, .focus)
        breakScreen.update()
        XCTAssertTrue(breakScreen.panels.isEmpty)
    }

    func testComesBackAfterFiveMoreMinutesOfFocus() {
        controller.toggle()
        pass(1500)
        controller.toggle()
        breakScreen.update()
        XCTAssertEqual(breakScreen.panels.count, 2)
        breakScreen.postpone()
        XCTAssertTrue(breakScreen.panels.isEmpty)
        pass(299)
        XCTAssertTrue(breakScreen.panels.isEmpty)
        pass(1)
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(breakScreen.panels.count, 2)
    }

    func testFollowsTheScreensAndTheSetting() {
        startBreak()
        screens.removeLast()
        breakScreen.update()
        XCTAssertEqual(breakScreen.panels.map(\.frame), screens)
        isOn = false
        breakScreen.update()
        XCTAssertTrue(breakScreen.panels.isEmpty)
        isOn = true
        breakScreen.update()
        XCTAssertEqual(breakScreen.panels.count, 1)
    }

    func testChoiceIsOffAtFirstAndKept() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        XCTAssertFalse(AppPreferences(defaults: defaults).coversScreenOnBreaks)
        AppPreferences(defaults: defaults).setCoversScreenOnBreaks(true)
        XCTAssertTrue(AppPreferences(defaults: defaults).coversScreenOnBreaks)
    }
}
