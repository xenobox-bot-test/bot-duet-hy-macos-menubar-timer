import AppKit
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class TaskRowTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "TaskRowTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
    private let today = DueDay(year: 2026, month: 5, day: 9)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func row(_ task: TaskItem, isActive: Bool = true, today: DueDay? = nil, number: Int? = 1, canStart: Bool = true) -> TaskRow {
        TaskRow(
            task: task,
            isActive: isActive,
            tracker: tracker,
            today: today ?? self.today,
            number: number,
            startFocus: canStart ? { [tracker] in tracker.selectTask(task.id) } : nil,
            copyList: {},
            editNote: {}
        )
    }

    func testARowThatShowsTheSameIsNotDrawnAgain() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        XCTAssertTrue(row(task) == row(task))
    }

    func testARowIsDrawnAgainWhenAnythingItShowsChanges() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        tracker.setFocusMinutes(50, for: task.id)
        let changed = try XCTUnwrap(tracker.data.tasks.first)
        XCTAssertFalse(row(task) == row(changed))
        XCTAssertFalse(row(task) == row(task, isActive: false))
        XCTAssertFalse(row(task) == row(task, today: today.adding(days: 1)))
        XCTAssertFalse(row(task) == row(task, number: 2))
        XCTAssertFalse(row(task) == row(task, canStart: false))
    }

    func testTheNameFieldStaysClosedAfterReturn() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        for number in 1...5 {
            let edited = TaskRow(task: task, isActive: true, tracker: tracker, today: today, draft: task.title)
            let host = NSHostingView(rootView: edited.frame(width: 268))
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 300, height: 80), styleMask: .titled, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            window.orderFrontRegardless()
            defer { window.close() }
            wait { window.firstResponder is NSTextView }
            let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
            editor.selectAll(nil)
            editor.insertText("Name \(number)", replacementRange: editor.selectedRange())
            editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
            wait { self.nameField(in: host) == nil }
            XCTAssertNil(nameField(in: host))
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
            XCTAssertNil(nameField(in: host))
            XCTAssertEqual(tracker.data.tasks.map(\.title), ["Name \(number)"])
        }
    }

    func testStepsAreTypedOneAfterAnother() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Move")).id
        let host = NSHostingView(rootView: StepsForm(tracker: tracker).frame(width: 268))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }
        for (step, note) in [("Pack books", "- [ ] Pack books"), ("Call Mina", "- [ ] Pack books\n- [ ] Call Mina")] {
            wait { (window.firstResponder as? NSTextView)?.string == "" }
            let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
            XCTAssertEqual(editor.string, "")
            editor.insertText(step, replacementRange: editor.selectedRange())
            editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
            wait { self.tracker.data.tasks.first?.note == note }
            XCTAssertEqual(tracker.data.tasks.first?.note, note)
        }
        wait { (window.firstResponder as? NSTextView)?.string == "" }
        (window.firstResponder as? NSTextView)?.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        wait { self.nameField(in: host) == nil }
        XCTAssertNil(nameField(in: host))
        XCTAssertEqual(tracker.data.tasks.map(\.id), [id])
    }

    private func wait(_ condition: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: 3)
        while !condition(), Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
    }

    private func nameField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        return view.subviews.lazy.compactMap { self.nameField(in: $0) }.first
    }
}

private struct StepsForm: View {
    let tracker: Tracker
    @State private var isAdding = true

    var body: some View {
        if let task = tracker.data.tasks.first {
            TaskNoteView(
                task: task,
                isEditing: false,
                isAddingSteps: isAdding,
                edit: {},
                addSteps: { tracker.addSteps($0, to: task.id) },
                setAddingSteps: { isAdding = $0 },
                finish: { _ in }
            )
        }
    }
}
