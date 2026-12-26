import AppKit
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class FloatingTimerTests: XCTestCase {
    private let frameName = "FloatingTimerTests-\(UUID().uuidString)"

    override func tearDown() async throws {
        NSWindow.removeFrame(usingName: frameName)
    }

    private func makeTimer() -> FloatingTimer {
        FloatingTimer(Color.red.frame(width: 176, height: 44), frameName: frameName)
    }

    func testStaysOnTopWithoutTakingTheKeyboard() throws {
        let timer = makeTimer()
        timer.setVisible(false)
        XCTAssertNil(timer.panel)
        timer.setVisible(true)
        let panel = try XCTUnwrap(timer.panel)
        defer { panel.close() }
        XCTAssertTrue(panel.isVisible)
        XCTAssertEqual(panel.level, .floating)
        XCTAssertFalse(panel.canBecomeKey)
        XCTAssertFalse(panel.hidesOnDeactivate)
        XCTAssertEqual(panel.frame.size, CGSize(width: 176, height: 44))
        XCTAssertTrue(try XCTUnwrap(NSScreen.main).visibleFrame.contains(panel.frame))
        XCTAssertTrue(try XCTUnwrap(panel.contentView).acceptsFirstMouse(for: nil))
        timer.setVisible(false)
        XCTAssertFalse(panel.isVisible)
        timer.setVisible(true)
        XCTAssertTrue(timer.panel === panel)
        XCTAssertTrue(panel.isVisible)
    }

    func testComesBackWhereItWasLeft() throws {
        let area = try XCTUnwrap(NSScreen.main).visibleFrame
        let place = NSPoint(x: area.minX + 120, y: area.midY.rounded())
        let timer = makeTimer()
        timer.setVisible(true)
        let panel = try XCTUnwrap(timer.panel)
        panel.setFrameOrigin(place)
        panel.saveFrame(usingName: frameName)
        panel.close()

        let next = makeTimer()
        next.setVisible(true)
        let nextPanel = try XCTUnwrap(next.panel)
        defer { nextPanel.close() }
        XCTAssertEqual(nextPanel.frame, CGRect(origin: place, size: CGSize(width: 176, height: 44)))
    }

    func testComesBackOnScreenWhenItsPlaceIsGone() throws {
        let timer = makeTimer()
        timer.setVisible(true)
        let panel = try XCTUnwrap(timer.panel)
        defer { panel.close() }
        timer.setVisible(false)
        panel.setFrameOrigin(NSPoint(x: -9000, y: -9000))
        timer.setVisible(true)
        XCTAssertTrue(try XCTUnwrap(NSScreen.main).visibleFrame.contains(panel.frame))
    }

    func testChoiceIsOffAtFirstKeptAndReported() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: frameName))
        defer { defaults.removePersistentDomain(forName: frameName) }
        let preferences = AppPreferences(defaults: defaults)
        var changes: [Bool] = []
        preferences.onFloatingTimerChange = { changes.append($0) }
        XCTAssertFalse(preferences.showsFloatingTimer)
        preferences.setShowsFloatingTimer(true)
        preferences.setShowsFloatingTimer(true)
        XCTAssertTrue(AppPreferences(defaults: defaults).showsFloatingTimer)
        preferences.setShowsFloatingTimer(false)
        XCTAssertEqual(changes, [true, false])
    }
}
