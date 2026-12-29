import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class MouseClicksTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "MouseClicksTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func mouse(_ type: NSEvent.EventType, clicks: Int) -> NSEvent? {
        NSEvent.mouseEvent(
            with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, clickCount: clicks, pressure: 1
        )
    }

    func testOnlyClicksOfTheMainButtonAreCounted() throws {
        XCTAssertEqual(MouseClicks.count(in: nil), 1)
        XCTAssertEqual(MouseClicks.count(in: try XCTUnwrap(mouse(.leftMouseUp, clicks: 2))), 2)
        XCTAssertEqual(MouseClicks.count(in: try XCTUnwrap(mouse(.leftMouseUp, clicks: 1))), 1)
        XCTAssertEqual(MouseClicks.count(in: try XCTUnwrap(mouse(.rightMouseUp, clicks: 2))), 1)
        let key = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, characters: " ", charactersIgnoringModifiers: " ", isARepeat: false, keyCode: 49
        )
        XCTAssertEqual(MouseClicks.count(in: try XCTUnwrap(key)), 1)
    }

    func testADoubleClickLeavesTheTaskPicked() throws {
        let first = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        let second = try XCTUnwrap(tracker.addTask(titled: "Read mail"))
        for (task, wasPicked) in [(first, true), (second, false)] {
            XCTAssertEqual(tracker.activeTask?.id == task.id, wasPicked)
            for clicks in 1...2 {
                let isPicked = tracker.activeTask?.id == task.id
                TaskRow(task: task, isActive: isPicked, tracker: tracker).pick(clicks: clicks)
            }
            XCTAssertEqual(tracker.activeTask?.id, task.id)
        }
        TaskRow(task: second, isActive: true, tracker: tracker).pick(clicks: 1)
        XCTAssertNil(tracker.activeTask)
    }
}
