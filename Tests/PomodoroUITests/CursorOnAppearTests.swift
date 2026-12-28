import AppKit
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class CursorOnAppearTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "CursorOnAppearTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testNoteThatOpensTakesTheCursorFromAnotherField() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.setNote("Ask Mina", for: id)
        let task = try XCTUnwrap(tracker.data.tasks.first)
        try expectCursor(in: "Ask Mina") {
            TaskNoteView(task: task, isEditing: true, edit: {}, finish: { _ in })
        }
    }

    func testTaskNameThatIsEditedTakesTheCursorFromAnotherField() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        try expectCursor(in: "Write report") {
            TaskRow(task: task, isActive: false, tracker: tracker, today: DueDay(.now), draft: task.title)
        }
    }

    private func expectCursor<Content: View>(
        in text: String,
        file: StaticString = #filePath,
        line: UInt = #line,
        @ViewBuilder content: () -> Content
    ) throws {
        let form = CursorForm()
        let host = NSHostingView(rootView: CursorFormView(form: form, content: content()))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 300, height: 300), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        let first = try XCTUnwrap(field(in: host), file: file, line: line)
        window.makeFirstResponder(first)
        XCTAssertEqual((window.firstResponder as? NSTextView)?.string, "Another field", file: file, line: line)
        form.isOpen = true
        let deadline = Date(timeIntervalSinceNow: 3)
        while (window.firstResponder as? NSTextView)?.string != text, Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        XCTAssertEqual((window.firstResponder as? NSTextView)?.string, text, file: file, line: line)
    }

    private func field(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        return view.subviews.lazy.compactMap { self.field(in: $0) }.first
    }
}

@MainActor
private final class CursorForm: ObservableObject {
    @Published var isOpen = false
}

private struct CursorFormView<Content: View>: View {
    @ObservedObject var form: CursorForm
    let content: Content
    @State private var other = "Another field"

    var body: some View {
        VStack {
            TextField("Other", text: $other)
            if form.isOpen { content }
        }
        .padding()
    }
}
