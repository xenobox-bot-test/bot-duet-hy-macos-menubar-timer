import XCTest
@testable import PomodoroCore

@MainActor
final class RecordProtectionTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    override func setUp() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try setWritable(true)
        try FileManager.default.removeItem(at: folder)
    }

    private func setWritable(_ isWritable: Bool) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: isWritable ? 0o755 : 0o555],
            ofItemAtPath: folder.path
        )
    }

    private func setAsideFiles() throws -> [Data] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent != "tracker.json" }
            .map { try Data(contentsOf: $0) }
    }

    func testBrokenCutOffAndEmptyFilesAreKeptWhenNewRecordsAreSaved() throws {
        let complete = try JSONEncoder().encode(TrackerData(tasks: [TaskItem(title: "Write report")]))
        let broken = [Data("not json".utf8), complete.dropLast(10), Data()]
        for (index, contents) in broken.enumerated() {
            try contents.write(to: store.fileURL)
            let tracker = Tracker(store: store)
            XCTAssertEqual(tracker.data, TrackerData())
            XCTAssertEqual(try tracker.unreadableFileCopy.map { try Data(contentsOf: $0) }, contents)
            tracker.addTask(titled: "New")
            XCTAssertNotNil(tracker.unreadableFileCopy)
            XCTAssertNil(tracker.storageError)
            XCTAssertEqual(try store.load(), tracker.data)
            XCTAssertEqual(try setAsideFiles().count, index + 1)
            XCTAssertTrue(try setAsideFiles().contains(contents))
        }
    }

    func testUnreadableFileIsNeverOverwrittenWhileItCannotBeSetAside() throws {
        let broken = Data("not json".utf8)
        try broken.write(to: store.fileURL)
        try setWritable(false)
        let tracker = Tracker(store: store)
        XCTAssertNotNil(tracker.storageError)
        XCTAssertNil(tracker.unreadableFileCopy)
        XCTAssertEqual(try Data(contentsOf: store.fileURL), broken)

        try setWritable(true)
        tracker.addTask(titled: "New")

        XCTAssertNil(tracker.storageError)
        XCTAssertEqual(try setAsideFiles(), [broken])
        XCTAssertEqual(try store.load().tasks.map(\.title), ["New"])
    }

    func testFileFromTheFirstVersionLoadsWithoutBeingSetAside() throws {
        let id = UUID()
        let json = """
        {"tasks":[{"id":"\(id.uuidString)","title":"Old","isDone":false,"completedFocuses":1}],
        "sessions":[{"phase":"focus","duration":1500,"endedAt":800000000,"taskID":"\(id.uuidString)"}]}
        """
        try Data(json.utf8).write(to: store.fileURL)
        let tracker = Tracker(store: store)
        XCTAssertNil(tracker.unreadableFileCopy)
        XCTAssertNil(tracker.storageError)
        tracker.addTask(titled: "New")
        let saved = try store.load()
        XCTAssertEqual(saved.tasks.map(\.title), ["Old", "New"])
        XCTAssertEqual(saved.sessions.map(\.taskID), [id])
        XCTAssertEqual(try setAsideFiles(), [])
    }

    func testFailedSaveKeepsTheOldFileAndIsRetried() throws {
        let tracker = Tracker(store: store)
        tracker.addTask(titled: "First")
        let saved = try Data(contentsOf: store.fileURL)
        try setWritable(false)
        tracker.addTask(titled: "Second")
        XCTAssertNotNil(tracker.storageError)
        XCTAssertEqual(tracker.data.tasks.count, 2)
        XCTAssertEqual(try Data(contentsOf: store.fileURL), saved)

        tracker.retryFailedSave(at: start)
        XCTAssertNotNil(tracker.storageError)
        try setWritable(true)
        tracker.retryFailedSave(at: start.addingTimeInterval(29))
        XCTAssertNotNil(tracker.storageError)
        tracker.retryFailedSave(at: start.addingTimeInterval(30))
        XCTAssertNil(tracker.storageError)
        XCTAssertEqual(try store.load(), tracker.data)
    }

    func testUnsavedRecordsAreSavedBeforeQuitting() throws {
        let tracker = Tracker(store: store)
        try setWritable(false)
        tracker.addTask(titled: "Only in memory")
        try setWritable(true)
        tracker.saveBeforeQuitting()
        XCTAssertEqual(try store.load(), tracker.data)
    }
}
