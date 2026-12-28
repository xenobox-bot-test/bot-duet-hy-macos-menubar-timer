import XCTest
@testable import PomodoroCore

@MainActor
final class TaskNoteTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "TaskNoteTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testTheNoteIsTrimmedAndSaved() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Pay rent")).id
        tracker.setNote("  Ask Mina\nabout the deposit \n", for: id)
        XCTAssertEqual(tracker.activeTask?.note, "Ask Mina\nabout the deposit")
        XCTAssertEqual(try store.load().tasks.first?.note, "Ask Mina\nabout the deposit")
        tracker.setNote("Lost", for: UUID())
        XCTAssertEqual(tracker.data.tasks.map(\.note), ["Ask Mina\nabout the deposit"])
    }

    func testAnEmptyNoteIsRemoved() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Pay rent")).id
        tracker.setNote("Ask Mina", for: id)
        tracker.setNote(" \n ", for: id)
        XCTAssertNil(tracker.activeTask?.note)
        XCTAssertNil(try store.load().tasks.first?.note)
    }

    func testOldFilesWithoutNotesStillOpen() throws {
        let old = Data(#"{"id":"11111111-1111-1111-1111-111111111111","title":"Pay rent","isDone":false,"completedFocuses":2}"#.utf8)
        let task = try JSONDecoder().decode(TaskItem.self, from: old)
        XCTAssertNil(task.note)
        XCTAssertEqual(task.completedFocuses, 2)
    }
}
