import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class MenuBarMenuTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "MenuBarMenuTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
    private let suite = "MenuBarMenuTests-\(UUID().uuidString)"
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private lazy var goal = DailyGoal(defaults: UserDefaults(suiteName: suite) ?? .standard)
    private lazy var controller = TimerController(timeSource: TimeSource(
        date: { [unowned self] in self.date },
        uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
    ))

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        UserDefaults().removePersistentDomain(forName: suite)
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

    func testClicksOnTheMenuBarIconAreToldApart() throws {
        let button = NSStatusBarButton(frame: CGRect(x: 0, y: 0, width: 60, height: 22))
        let bar = window(with: button)
        let other = window(with: NSButton(title: "Start", target: nil, action: nil))
        defer { [bar, other].forEach { $0.close() } }
        XCTAssertEqual(MenuBarMenu.click(for: try click(.rightMouseDown, in: bar)), .menu)
        XCTAssertEqual(MenuBarMenu.click(for: try click(.leftMouseDown, .control, in: bar)), .menu)
        XCTAssertEqual(MenuBarMenu.click(for: try click(.leftMouseDown, [.control, .option], in: bar)), .menu)
        XCTAssertEqual(MenuBarMenu.click(for: try click(.leftMouseDown, .option, in: bar)), .startOrPause)
        XCTAssertNil(MenuBarMenu.click(for: try click(.leftMouseDown, in: bar)))
        XCTAssertNil(MenuBarMenu.click(for: try click(.leftMouseDown, .command, in: bar)))
        XCTAssertTrue(MenuBarMenu.button(under: try click(.rightMouseDown, in: bar)) === button)
        XCTAssertNil(MenuBarMenu.button(under: try click(.rightMouseDown, in: other)))
    }

    func testOptionClickThatOnlyRunsTheButtonStartsAndPausesInsteadOfOpeningThePopover() {
        let popover = PopoverSwitch()
        let button = NSStatusBarButton(frame: CGRect(x: 0, y: 0, width: 60, height: 22))
        button.target = popover
        button.action = #selector(PopoverSwitch.toggle)
        let menu = MenuBarMenu(controller: controller, tracker: tracker, goal: goal, addTask: {}, openSettings: {})
        var keys: NSEvent.ModifierFlags = []
        menu.heldKeys = { keys }
        menu.takeOver(button)
        menu.takeOver(button)

        button.performClick(nil)
        XCTAssertEqual(popover.count, 1)
        XCTAssertFalse(controller.timer.isRunning)

        keys = .option
        button.performClick(nil)
        XCTAssertTrue(controller.timer.isRunning)
        button.performClick(nil)
        XCTAssertTrue(controller.timer.isPaused)
        XCTAssertEqual(popover.count, 1)

        keys = []
        button.performClick(nil)
        XCTAssertEqual(popover.count, 2)
    }

    func testTheMenuRunsTheTimerAndOpensTheSettings() throws {
        var added = 0
        var opened = 0
        let menu = MenuBarMenu(
            controller: controller, tracker: tracker, goal: goal, addTask: { added += 1 }, openSettings: { opened += 1 }
        )
        let titles = ["Start", "Extend by 5 minutes", "Skip to the next phase", "Add a task", "Settings", "Quit"]
        XCTAssertEqual(menu.actions.map(\.title), ["Focus · 25 min"] + titles)
        menu.actions.first { $0.title == "Start" }?.run()
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(menu.actions[1].title, "Pause")
        menu.actions.first { $0.title == "Settings" }?.run()
        XCTAssertEqual(opened, 1)
        XCTAssertEqual(added, 0)
        menu.actions.first { $0.title == "Add a task" }?.run()
        XCTAssertEqual(added, 1)
        XCTAssertEqual(opened, 1)
        tracker.addTask(titled: "Write report")
        tracker.addTask(titled: "Read book")
        let after = menu.actions.map(\.title)
        XCTAssertTrue(after.contains("Finish Write report"))
        XCTAssertTrue(after.contains("Pick a task"))
    }

    func testTheMenuStartsWithTheTimeAndTodaysCount() throws {
        let resources = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/ko.lproj")
        let korean = Strings(bundle: try XCTUnwrap(Bundle(url: resources)))
        func facts(_ strings: Strings = .main, _ locale: String = "en_US") throws -> [String] {
            let menu = MenuBarMenu(
                controller: controller, tracker: tracker, goal: goal, strings: strings,
                locale: Locale(identifier: locale), timeZone: try XCTUnwrap(TimeZone(identifier: "Asia/Seoul")),
                addTask: {}, openSettings: {}
            )
            return menu.actions.prefix { !$0.isEnabled }.map { $0.title.replacing("\u{202F}", with: " ") }
        }
        controller.toggle()
        XCTAssertEqual(try facts().first, "Focus · 25 min · Until 3:38 PM")
        XCTAssertEqual(try facts(korean, "ko_KR").first, "집중 · 25분 · 오후 3:38까지")
        date += 90
        controller.toggle()
        XCTAssertEqual(try facts().first, "Focus · 24 min · Paused")
        XCTAssertEqual(try facts(korean, "ko_KR").first, "집중 · 24분 · 멈춤")
        XCTAssertFalse(try facts().contains { $0.contains("Today") })
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - 60))
        goal.setTarget(4)
        XCTAssertEqual(try facts(), ["Focus · 24 min · Paused", "Today: 1 of 4 sessions"])
        XCTAssertEqual(try facts(korean, "ko_KR").last, "오늘 4회 중 1회")
        controller.toggle()
        date += 1410
        controller.refresh()
        XCTAssertEqual(try facts().first, "Short Break · 5 min")
        controller.postponeBreak()
        XCTAssertEqual(try facts().first, "Short Break · 5 min · Break at 3:43 PM")
        XCTAssertEqual(try facts(korean, "ko_KR").first, "짧은 휴식 · 5분 · 오후 3:43에 쉬어요")
    }
}

private final class PopoverSwitch: NSObject {
    private(set) var count = 0

    @objc func toggle(_ sender: Any?) { count += 1 }
}
