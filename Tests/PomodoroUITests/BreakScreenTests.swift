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

    private func noteEditor(in screen: BreakScreen) throws -> NSTextView {
        let panel = try XCTUnwrap(screen.panels.first)
        panel.contentView?.layoutSubtreeIfNeeded()
        let field = try XCTUnwrap(panel.contentView.flatMap { textField(in: $0) })
        XCTAssertTrue(panel.makeFirstResponder(field))
        return try XCTUnwrap(panel.firstResponder as? NSTextView)
    }

    private func textField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        return view.subviews.lazy.compactMap { self.textField(in: $0) }.first
    }

    private func settle(until isDone: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: 2)
        while !isDone(), Date() < deadline { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02)) }
    }

    func testTakesANoteAboutTheFocusThatJustEnded() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: suite, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
        let screen = BreakScreen(controller: controller, tracker: tracker, isOn: { true }, screens: { [screens] in screens }, level: .normal)
        controller.onCompletion = tracker.record
        controller.toggle()
        date += 1500
        controller.refresh()
        controller.toggle()
        screen.update()
        defer { screen.hide() }
        var editor = try noteEditor(in: screen)
        editor.insertText("Half a", replacementRange: editor.selectedRange())
        editor.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        settle { screen.panels.isEmpty }
        XCTAssertTrue(screen.panels.isEmpty)
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(tracker.data.sessions.map(\.note), [nil])

        let again = BreakScreen(controller: controller, tracker: tracker, isOn: { true }, screens: { [screens] in screens }, level: .normal)
        again.update()
        defer { again.hide() }
        editor = try noteEditor(in: again)
        editor.insertText("First draft", replacementRange: editor.selectedRange())
        editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        settle { tracker.data.sessions.last?.note != nil }
        XCTAssertEqual(tracker.data.sessions.map(\.note), ["First draft"])
        XCTAssertEqual(again.panels.count, 2)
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
