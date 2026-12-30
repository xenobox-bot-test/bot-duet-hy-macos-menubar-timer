import AppKit
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class QuickEntryTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "QuickEntryTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))

    private lazy var controller = TimerController()

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testOpensOnTopReadyForTypingAndClosesAgain() throws {
        let entry = QuickEntry(tracker: tracker, controller: controller)
        entry.toggle()
        let panel = try XCTUnwrap(entry.panel)
        XCTAssertTrue(panel.isVisible)
        XCTAssertTrue(panel.canBecomeKey)
        XCTAssertEqual(panel.level, .floating)
        XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
        XCTAssertTrue(try XCTUnwrap(NSScreen.main).visibleFrame.contains(panel.frame))
        entry.toggle()
        XCTAssertNil(entry.panel)
        XCTAssertFalse(panel.isVisible)
        entry.toggle()
        XCTAssertNotNil(entry.panel)
        entry.toggle()
    }

    func testShowingItTwiceKeepsTheSameWindow() throws {
        let entry = QuickEntry(tracker: tracker, controller: controller)
        entry.show()
        let panel = try XCTUnwrap(entry.panel)
        entry.show()
        XCTAssertTrue(entry.panel === panel)
        XCTAssertTrue(panel.isVisible)
        entry.toggle()
    }

    func testTheFieldHasTheFocusAsSoonAsItOpens() throws {
        let entry = QuickEntry(tracker: tracker, controller: controller)
        entry.toggle()
        let panel = try XCTUnwrap(entry.panel)
        let deadline = Date(timeIntervalSinceNow: 2)
        while !(panel.firstResponder is NSTextView), Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        let editor = try XCTUnwrap(panel.firstResponder as? NSTextView)
        editor.insertText("Read book", replacementRange: NSRange(location: 0, length: 0))
        XCTAssertEqual(editor.string, "Read book")
        entry.toggle()
    }

    func testAddsTheTypedTaskAndCloses() {
        var closed = 0
        let view = QuickEntryView(tracker: tracker, controller: controller, title: "Read book /3") { closed += 1 }
        let lines = AccessibilityReader.read("quick entry", view, after: [.press("Add")])
        XCTAssertTrue(lines.contains { $0.contains("Add a task") })
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Read book"])
        XCTAssertEqual(tracker.data.tasks.map(\.estimatedFocuses), [3])
        XCTAssertEqual(closed, 1)
    }

    func testShowsHowTheTypedDetailsAreRead() {
        let today = DueDay(year: 2026, month: 12, day: 30)
        func lines(_ title: String) -> [String] {
            let view = QuickEntryView(tracker: tracker, controller: controller, today: today, title: title) {}
                .environment(\.locale, Locale(identifier: "en_US"))
            return AccessibilityReader.read("quick entry \(title)", view)
        }
        let hint = "/3 plans 3 sessions, /50m sets the length, @fri the due date"
        XCTAssertTrue(lines("").contains { $0.contains(hint) })
        XCTAssertTrue(lines("Pay rent").contains { $0.contains(hint) })
        let read = lines("Pay rent /2 @1/15")
        XCTAssertTrue(read.contains { $0.contains("Estimated focus sessions: 2, Due Fri, Jan 15") }, "\(read)")
        XCTAssertFalse(read.contains { $0.contains(hint) })
    }

    func testATagIsFinishedInTheWindowWithoutChangingItsSize() {
        tracker.addTask(titled: "Write #work")
        let view = QuickEntryView(tracker: tracker, controller: controller, title: "Call bank #w") {}
        XCTAssertTrue(AccessibilityReader.read("quick entry tag", view).contains { $0.contains("#work") })
        _ = AccessibilityReader.read("quick entry tag added", view, after: [.press("#work"), .press("Add")])
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Write #work", "Call bank #work"])
        let sizes = ["", "Call bank #w", "Pay rent /2"].map { title in
            NSHostingView(rootView: QuickEntryView(tracker: tracker, controller: controller, title: title) {}).fittingSize
        }
        XCTAssertEqual(Set(sizes.map(\.height)).count, 1, "\(sizes)")
        XCTAssertEqual(sizes.first?.width, 380)
    }

    private func paste(_ text: String, into entry: QuickEntry) throws -> NSTextView? {
        entry.toggle()
        let panel = try XCTUnwrap(entry.panel)
        let deadline = Date(timeIntervalSinceNow: 2)
        while !(panel.firstResponder is NSTextView), Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        let editor = try XCTUnwrap(panel.firstResponder as? NSTextView)
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        XCTAssertTrue(editor.readSelection(from: pasteboard))
        editor.didChangeText()
        let end = Date(timeIntervalSinceNow: 1)
        while entry.panel != nil, editor.string.contains("\n"), Date() < end {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        return entry.panel == nil ? nil : editor
    }

    func testPastedLinesBecomeTasksWithTheirSteps() throws {
        let entry = QuickEntry(tracker: tracker, controller: controller)
        XCTAssertNil(try paste("- Move /2\n  - Pack books\n- Call Mina\n", into: entry))
        XCTAssertNil(entry.panel)
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Move", "Call Mina"])
        XCTAssertEqual(tracker.data.tasks.map(\.estimatedFocuses), [2, nil])
        XCTAssertEqual(tracker.data.tasks.map(\.note), ["- [ ] Pack books", nil])
        XCTAssertEqual(tracker.addedTasks.count, 2)
    }

    func testOnePastedLineWaitsInTheField() throws {
        let entry = QuickEntry(tracker: tracker, controller: controller)
        let editor = try XCTUnwrap(try paste("- Read book\n", into: entry))
        XCTAssertEqual(editor.string, "Read book")
        XCTAssertTrue(tracker.data.tasks.isEmpty)
        entry.toggle()
    }

    func testAddsTheTypedTaskAndStartsFocusOnIt() {
        var closed = 0
        tracker.addTask(titled: "Write report")
        let view = QuickEntryView(tracker: tracker, controller: controller, title: "Call Mina /2") { closed += 1 }
        _ = AccessibilityReader.read("quick entry start", view, after: [.press("Add this task and start focus")])
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Write report", "Call Mina"])
        XCTAssertEqual(tracker.data.tasks.last?.estimatedFocuses, 2)
        XCTAssertEqual(tracker.data.activeTaskID, tracker.data.tasks.last?.id)
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(controller.timer.phase, .focus)
        XCTAssertEqual(closed, 1)
    }

    func testStartingFromTheWindowLeavesABreak() {
        controller.skip()
        XCTAssertTrue(controller.timer.phase.isBreak)
        let view = QuickEntryView(tracker: tracker, controller: controller, title: "Call Mina") {}
        _ = AccessibilityReader.read("quick entry break", view, after: [.press("Add this task and start focus")])
        XCTAssertEqual(controller.timer.phase, .focus)
        XCTAssertTrue(controller.timer.isRunning)
    }

    func testAnEmptyTitleAddsNothing() {
        var closed = 0
        _ = AccessibilityReader.read("quick entry empty", QuickEntryView(tracker: tracker, controller: controller, title: " ") { closed += 1 }, after: [.press("Add")])
        _ = AccessibilityReader.read("quick entry empty start", QuickEntryView(tracker: tracker, controller: controller, title: " ") { closed += 1 }, after: [.press("Add this task and start focus")])
        XCTAssertTrue(tracker.data.tasks.isEmpty)
        XCTAssertFalse(controller.timer.isRunning)
        XCTAssertEqual(closed, 0)
    }
}
