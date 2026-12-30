import AppKit
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class FloatingTimerTests: XCTestCase {
    private let frameName = "FloatingTimerTests-\(UUID().uuidString)"

    override func tearDown() async throws {
        NSWindow.removeFrame(usingName: frameName)
    }

    private func makeTimer() -> FloatingTimer {
        FloatingTimer(Color.red.frame(width: 176, height: 44), frameName: frameName)
    }

    func testStaysOnTopWithoutTakingTheKeyboard() throws {
        let timer = makeTimer()
        timer.setVisible(false)
        XCTAssertNil(timer.panel)
        timer.setVisible(true)
        let panel = try XCTUnwrap(timer.panel)
        defer { panel.close() }
        XCTAssertTrue(panel.isVisible)
        XCTAssertEqual(panel.level, .floating)
        XCTAssertFalse(panel.canBecomeKey)
        XCTAssertFalse(panel.hidesOnDeactivate)
        XCTAssertEqual(panel.frame.size, CGSize(width: 176, height: 44))
        XCTAssertTrue(try XCTUnwrap(NSScreen.main).visibleFrame.contains(panel.frame))
        XCTAssertTrue(try XCTUnwrap(panel.contentView).acceptsFirstMouse(for: nil))
        timer.setVisible(false)
        XCTAssertFalse(panel.isVisible)
        timer.setVisible(true)
        XCTAssertTrue(timer.panel === panel)
        XCTAssertTrue(panel.isVisible)
    }

    func testComesBackWhereItWasLeft() throws {
        let area = try XCTUnwrap(NSScreen.main).visibleFrame
        let place = NSPoint(x: area.minX + 120, y: area.midY.rounded())
        let timer = makeTimer()
        timer.setVisible(true)
        let panel = try XCTUnwrap(timer.panel)
        panel.setFrameOrigin(place)
        panel.saveFrame(usingName: frameName)
        panel.close()

        let next = makeTimer()
        next.setVisible(true)
        let nextPanel = try XCTUnwrap(next.panel)
        defer { nextPanel.close() }
        XCTAssertEqual(nextPanel.frame, CGRect(origin: place, size: CGSize(width: 176, height: 44)))
    }

    func testGrowsAwayFromTheNearestCorner() {
        let area = CGRect(x: 0, y: 0, width: 1000, height: 800)
        func resized(x: CGFloat, y: CGFloat) -> CGRect {
            FloatingTimer.frame(
                CGRect(x: x, y: y, width: 176, height: 44), resizedTo: CGSize(width: 264, height: 66), in: area
            )
        }
        XCTAssertEqual(resized(x: 804, y: 20).origin, CGPoint(x: 716, y: 20))
        XCTAssertEqual(resized(x: 20, y: 20).origin, CGPoint(x: 20, y: 20))
        XCTAssertEqual(resized(x: 20, y: 736).origin, CGPoint(x: 20, y: 714))
        XCTAssertEqual(resized(x: 804, y: 736).origin, CGPoint(x: 716, y: 714))
        XCTAssertEqual(resized(x: 804, y: 736).size, CGSize(width: 264, height: 66))
    }

    func testSizeIsKeptAndTheWindowFollowsIt() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: frameName))
        let folder = FileManager.default.temporaryDirectory.appending(path: frameName)
        defer {
            defaults.removePersistentDomain(forName: frameName)
            try? FileManager.default.removeItem(at: folder)
        }
        let preferences = AppPreferences(defaults: defaults)
        let view = FloatingTimerView(
            controller: TimerController(),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            preferences: preferences
        )
        let timer = FloatingTimer(view, frameName: frameName)
        preferences.onFloatingTimerSizeChange = { timer.resize(to: FloatingTimerView.size(isLarge: $0)) }
        timer.setVisible(true)
        let panel = try XCTUnwrap(timer.panel)
        defer { panel.close() }
        let usual = panel.frame
        preferences.setShowsLargeFloatingTimer(true)
        RunLoop.main.run(until: Date() + 0.2)
        XCTAssertEqual(panel.frame.size, CGSize(width: 264, height: 66))
        XCTAssertEqual(panel.contentView?.frame.size, panel.frame.size)
        XCTAssertTrue(try XCTUnwrap(NSScreen.main).visibleFrame.contains(panel.frame))
        XCTAssertTrue(AppPreferences(defaults: defaults).showsLargeFloatingTimer)
        preferences.setShowsLargeFloatingTimer(false)
        RunLoop.main.run(until: Date() + 0.2)
        XCTAssertEqual(panel.frame, usual)
    }

    func testComesBackOnScreenWhenItsPlaceIsGone() throws {
        let timer = makeTimer()
        timer.setVisible(true)
        let panel = try XCTUnwrap(timer.panel)
        defer { panel.close() }
        timer.setVisible(false)
        panel.setFrameOrigin(NSPoint(x: -9000, y: -9000))
        timer.setVisible(true)
        XCTAssertTrue(try XCTUnwrap(NSScreen.main).visibleFrame.contains(panel.frame))
    }

    func testRightClickOpensAMenuThatRunsTheChoice() throws {
        let view = WindowDragArea.DragView()
        let event = try XCTUnwrap(NSEvent.mouseEvent(
            with: .rightMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        XCTAssertNil(view.menu(for: event))
        var chosen: [String] = []
        view.actions = {
            [
                MenuAction(title: "First") { chosen.append("First") },
                MenuAction(title: "Second", isEnabled: false) { chosen.append("Second") },
                MenuAction(title: "Third") { chosen.append("Third") }
            ]
        }
        let menu = try XCTUnwrap(view.menu(for: event))
        XCTAssertEqual(menu.items.map(\.title), ["First", "Second", "Third"])
        XCTAssertEqual(menu.items.map(\.isEnabled), [true, false, true])
        menu.performActionForItem(at: 2)
        XCTAssertEqual(chosen, ["Third"])
    }

    func testStepsAreTickedInOrderFromTheMenu() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: frameName))
        let folder = FileManager.default.temporaryDirectory.appending(path: frameName)
        defer {
            defaults.removePersistentDomain(forName: frameName)
            try? FileManager.default.removeItem(at: folder)
        }
        let controller = TimerController()
        let tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
        func steps() -> [MenuAction] {
            SmallTimerMenu.actions(
                controller: controller, tracker: tracker, preferences: AppPreferences(defaults: defaults), strings: .main
            ).filter { $0.title.hasPrefix("Mark ") }
        }
        let id = try XCTUnwrap(tracker.addTask(titled: "Move")).id
        XCTAssertEqual(steps().map(\.title), [])
        tracker.setNote("Moving day\n- [x] Pack books\n- Return the keys\n- Clean", for: id)
        XCTAssertEqual(steps().map(\.title), ["Mark Return the keys as done"])
        steps().first?.run()
        XCTAssertEqual(tracker.activeTask?.note, "Moving day\n- [x] Pack books\n- [x] Return the keys\n- Clean")
        XCTAssertEqual(steps().map(\.title), ["Mark Clean as done"])
        controller.skip()
        XCTAssertEqual(steps().map(\.title), [])
        controller.skip()
        steps().first?.run()
        XCTAssertEqual(steps().map(\.title), [])
        XCTAssertEqual(tracker.activeTask?.isDone, false)
    }

    func testAnotherTaskIsPickedFromTheMenu() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: frameName))
        let folder = FileManager.default.temporaryDirectory.appending(path: frameName)
        defer {
            defaults.removePersistentDomain(forName: frameName)
            try? FileManager.default.removeItem(at: folder)
        }
        let controller = TimerController()
        let tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
        func item() -> NSMenuItem? {
            ActionMenu(SmallTimerMenu.actions(
                controller: controller, tracker: tracker, preferences: AppPreferences(defaults: defaults), strings: .main
            )).item(withTitle: "Pick a task")
        }
        func submenu() -> NSMenu? { item()?.submenu }
        XCTAssertNil(submenu())
        tracker.addTask(titled: "Write report")
        XCTAssertNil(submenu())
        tracker.addTasks(titled: ["Read book"] + (1...10).map { "Task \($0)" })
        let menu = try XCTUnwrap(submenu())
        XCTAssertEqual(menu.items.prefix(3).map(\.title), ["Write report", "Read book", "Task 1"])
        XCTAssertEqual(menu.items.count, 9)
        let parent = try XCTUnwrap(item())
        XCTAssertTrue(parent.target === parent.submenu)
        XCTAssertEqual(menu.items.prefix(2).map(\.state), [.on, .off])
        menu.performActionForItem(at: 0)
        XCTAssertEqual(tracker.activeTask?.title, "Write report")
        menu.performActionForItem(at: 1)
        XCTAssertEqual(tracker.activeTask?.title, "Read book")
        controller.skip()
        XCTAssertEqual(try XCTUnwrap(submenu()).items.prefix(2).map(\.state), [.off, .on])
    }

    func testDroppedTextAndLinksBecomeTitles() throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name(frameName))
        defer { pasteboard.releaseGlobally() }
        func titles(_ contents: [NSPasteboard.PasteboardType: String]) -> [String] {
            pasteboard.clearContents()
            for (type, text) in contents { pasteboard.setString(text, forType: type) }
            return DroppedTasks.tasks(on: pasteboard).map(\.title)
        }
        XCTAssertEqual(titles([:]), [])
        XCTAssertEqual(titles([.string: " \n "]), [])
        XCTAssertEqual(titles([.string: "- Buy milk\n- Call bank\n"]), ["Buy milk", "Call bank"])
        let link = "https://example.com/report"
        XCTAssertEqual(titles([.URL: link, .string: link]), [link])
        XCTAssertEqual(titles([.URL: link, .string: link, DroppedTasks.linkName: "Report\n"]), ["Report \(link)"])
        XCTAssertEqual(titles([.URL: link, DroppedTasks.linkName: link]), [link])
        XCTAssertEqual(titles([.string: "- Move\n  - Pack books"]), ["Move"])
        XCTAssertEqual(DroppedTasks.tasks(on: pasteboard).first?.note, "- [ ] Pack books")
        XCTAssertEqual(titles([.URL: "file:///tmp/report.pdf", .string: "report.pdf"]), ["report.pdf"])
    }

    func testMenuNamesTheTaskOnlyDuringFocus() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: frameName))
        let folder = FileManager.default.temporaryDirectory.appending(path: frameName)
        defer {
            defaults.removePersistentDomain(forName: frameName)
            try? FileManager.default.removeItem(at: folder)
        }
        let controller = TimerController()
        let tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
        func titles() -> [String] {
            SmallTimerMenu.actions(
                controller: controller, tracker: tracker, preferences: AppPreferences(defaults: defaults), strings: .main
            ).map(\.title)
        }
        tracker.addTask(titled: String(repeating: "a", count: 60))
        XCTAssertTrue(titles().contains("Finish " + String(repeating: "a", count: 40) + "…"))
        controller.skip()
        XCTAssertEqual(titles(), ["Extend by 5 minutes", "Skip to the next phase", "Make it larger", "Hide the small timer"])
    }

    func testMenuCountsInterruptionsOnlyInAStartedFocus() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: frameName)
        defer { try? FileManager.default.removeItem(at: folder) }
        let controller = TimerController()
        let tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
        func actions() -> [MenuAction] {
            SmallTimerMenu.sharedActions(controller: controller, tracker: tracker, strings: .main)
        }
        let usual = ["Extend by 5 minutes", "Skip to the next phase"]
        XCTAssertEqual(actions().map(\.title), usual)
        controller.toggle()
        XCTAssertEqual(actions().map(\.title), usual + ["Count an interruption"])
        actions().last?.run()
        XCTAssertEqual(tracker.data.interruptions, 1)
        XCTAssertEqual(actions().map(\.title), usual + ["Count an interruption (1 so far)", "Take back 1 interruption"])
        controller.toggle()
        actions().first { $0.title == "Count an interruption (1 so far)" }?.run()
        XCTAssertEqual(tracker.data.interruptions, 2)
        actions().last?.run()
        actions().last?.run()
        XCTAssertNil(tracker.data.interruptions)
        controller.skip()
        XCTAssertEqual(actions().map(\.title), usual)
    }

    func testMenuPostponesABreakThatJustBegan() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: frameName)
        defer { try? FileManager.default.removeItem(at: folder) }
        var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let controller = TimerController(timeSource: TimeSource(date: { date }, uptime: { date.timeIntervalSinceReferenceDate }))
        let tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
        func actions() -> [MenuAction] {
            SmallTimerMenu.sharedActions(controller: controller, tracker: tracker, strings: .main)
        }
        let usual = ["Extend by 5 minutes", "Skip to the next phase"]
        controller.toggle()
        XCTAssertFalse(actions().contains { $0.title == "5 more minutes of focus" })
        date += 1500
        controller.refresh()
        XCTAssertEqual(actions().map(\.title), ["5 more minutes of focus"] + usual)
        actions().first?.run()
        XCTAssertEqual(controller.postponedUntil, date + 300)
        XCTAssertEqual(actions().map(\.title), usual)
        date += 300
        controller.refresh()
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(actions().map(\.title), usual)
    }

    func testChoiceIsOffAtFirstKeptAndReported() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: frameName))
        defer { defaults.removePersistentDomain(forName: frameName) }
        let preferences = AppPreferences(defaults: defaults)
        var changes: [Bool] = []
        preferences.onFloatingTimerChange = { changes.append($0) }
        XCTAssertFalse(preferences.showsFloatingTimer)
        preferences.setShowsFloatingTimer(true)
        preferences.setShowsFloatingTimer(true)
        XCTAssertTrue(AppPreferences(defaults: defaults).showsFloatingTimer)
        preferences.setShowsFloatingTimer(false)
        XCTAssertEqual(changes, [true, false])
    }
}
