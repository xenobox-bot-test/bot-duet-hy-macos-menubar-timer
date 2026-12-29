import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class QuickEntryTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "QuickEntryTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testOpensOnTopReadyForTypingAndClosesAgain() throws {
        let entry = QuickEntry(tracker: tracker)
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

    func testTheFieldHasTheFocusAsSoonAsItOpens() throws {
        let entry = QuickEntry(tracker: tracker)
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
        let view = QuickEntryView(tracker: tracker, title: "Read book /3") { closed += 1 }
        let lines = AccessibilityReader.read("quick entry", view, after: [.press("Add")])
        XCTAssertTrue(lines.contains { $0.contains("Add a task") })
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Read book"])
        XCTAssertEqual(tracker.data.tasks.map(\.estimatedFocuses), [3])
        XCTAssertEqual(closed, 1)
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
        let entry = QuickEntry(tracker: tracker)
        XCTAssertNil(try paste("- Move /2\n  - Pack books\n- Call Mina\n", into: entry))
        XCTAssertNil(entry.panel)
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Move", "Call Mina"])
        XCTAssertEqual(tracker.data.tasks.map(\.estimatedFocuses), [2, nil])
        XCTAssertEqual(tracker.data.tasks.map(\.note), ["- [ ] Pack books", nil])
        XCTAssertEqual(tracker.addedTasks.count, 2)
    }

    func testOnePastedLineWaitsInTheField() throws {
        let entry = QuickEntry(tracker: tracker)
        let editor = try XCTUnwrap(try paste("- Read book\n", into: entry))
        XCTAssertEqual(editor.string, "Read book")
        XCTAssertTrue(tracker.data.tasks.isEmpty)
        entry.toggle()
    }

    func testAnEmptyTitleAddsNothing() {
        var closed = 0
        _ = AccessibilityReader.read("quick entry empty", QuickEntryView(tracker: tracker, title: " ") { closed += 1 }, after: [.press("Add")])
        XCTAssertTrue(tracker.data.tasks.isEmpty)
        XCTAssertEqual(closed, 0)
    }
}
