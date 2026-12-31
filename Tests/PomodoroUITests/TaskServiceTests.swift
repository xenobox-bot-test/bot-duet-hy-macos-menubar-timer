import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class TaskServiceTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "TaskServiceTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var information: [String: Any] {
        get throws {
            let file = URL(filePath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .appending(path: "Resources/Info.plist")
            let contents = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil)
            return try XCTUnwrap(contents as? [String: Any])
        }
    }

    private func send(_ text: String) -> NSString? {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        var problem: NSString?
        TaskService(tracker: tracker).addTasks(pasteboard, userData: nil, error: &problem)
        return problem
    }

    func testSelectedTextBecomesTasksThatCanBeTakenBack() {
        XCTAssertNil(send("Read the contract\n"))
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Read the contract"])
        XCTAssertNil(send("- Move\n  - Pack books\n- Call Mina"))
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Read the contract", "Move", "Call Mina"])
        XCTAssertEqual(tracker.data.tasks[1].note, "- [ ] Pack books")
        tracker.takeBackAddedTasks()
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Read the contract"])
    }

    func testTextWithoutWordsIsRefused() {
        XCTAssertEqual(send(" \n "), "There is no text to add")
        XCTAssertTrue(tracker.data.tasks.isEmpty)
    }

    func testTheMenuItemCallsTheAppAndIsTranslated() throws {
        let service = try XCTUnwrap((information["NSServices"] as? [[String: Any]])?.first)
        let message = try XCTUnwrap(service["NSMessage"] as? String)
        XCTAssertTrue(TaskService(tracker: tracker).responds(to: Selector("\(message):userData:error:")))
        XCTAssertEqual(service["NSPortName"] as? String, try information["CFBundleExecutable"] as? String)
        let title = try XCTUnwrap((service["NSMenuItem"] as? [String: String])?["default"])
        for language in ["en", "ko"] {
            let file = URL(filePath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .appending(path: "Resources/\(language).lproj/ServicesMenu.strings")
            let titles = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil) as? [String: String]
            XCTAssertNotNil(titles?[title], language)
        }
    }
}
