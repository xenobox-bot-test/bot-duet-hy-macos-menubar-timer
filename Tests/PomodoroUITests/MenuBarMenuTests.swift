import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class MenuBarMenuTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "MenuBarMenuTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
    private let controller = TimerController()

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func click(_ type: NSEvent.EventType, _ modifiers: NSEvent.ModifierFlags = [], in window: NSWindow) throws -> NSEvent {
        try XCTUnwrap(NSEvent.mouseEvent(
            with: type, location: NSPoint(x: 5, y: 5), modifierFlags: modifiers, timestamp: 0, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    private func window(with view: NSView) -> NSWindow {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 60, height: 22), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(view)
        window.orderFrontRegardless()
        return window
    }

    func testOnlyARightClickOnTheMenuBarIconOpensTheMenu() throws {
        let button = NSStatusBarButton(frame: CGRect(x: 0, y: 0, width: 60, height: 22))
        let bar = window(with: button)
        let other = window(with: NSButton(title: "Start", target: nil, action: nil))
        defer { [bar, other].forEach { $0.close() } }
        XCTAssertTrue(MenuBarMenu.button(for: try click(.rightMouseDown, in: bar)) === button)
        XCTAssertTrue(MenuBarMenu.button(for: try click(.leftMouseDown, .control, in: bar)) === button)
        XCTAssertNil(MenuBarMenu.button(for: try click(.leftMouseDown, in: bar)))
        XCTAssertNil(MenuBarMenu.button(for: try click(.rightMouseDown, in: other)))
    }

    func testTheMenuRunsTheTimerAndOpensTheSettings() throws {
        var added = 0
        var opened = 0
        let menu = MenuBarMenu(controller: controller, tracker: tracker, addTask: { added += 1 }, openSettings: { opened += 1 })
        let titles = ["Start", "Extend by 5 minutes", "Skip to the next phase", "Add a task", "Settings", "Quit"]
        XCTAssertEqual(menu.actions.map(\.title), titles)
        menu.actions.first?.run()
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(menu.actions.first?.title, "Pause")
        menu.actions.first { $0.title == "Settings" }?.run()
        XCTAssertEqual(opened, 1)
        XCTAssertEqual(added, 0)
        menu.actions.first { $0.title == "Add a task" }?.run()
        XCTAssertEqual(added, 1)
        XCTAssertEqual(opened, 1)
        tracker.addTask(titled: "Write report")
        tracker.addTask(titled: "Read book")
        XCTAssertEqual(
            menu.actions.map(\.title).dropFirst(3).prefix(3), ["Count an interruption", "Finish Write report", "Pick a task"]
        )
    }
}
