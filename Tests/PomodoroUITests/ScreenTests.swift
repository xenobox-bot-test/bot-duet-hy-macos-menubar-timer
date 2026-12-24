import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class ScreenTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private lazy var folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroUITests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var controller = TimerController(timeSource: TimeSource(
        date: { [unowned self] in self.date },
        uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
    ))

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func popover(_ tracker: Tracker) throws -> TimerPopover {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: folder.lastPathComponent))
        return TimerPopover(
            controller: controller,
            tracker: tracker,
            settings: ConfigurationStore(defaults: defaults),
            loginItem: loginItem(.off)
        )
    }

    private func loginItem(_ status: LoginItemStatus) -> LoginItem {
        LoginItem(service: LoginItemService(status: { status }, register: {}, unregister: {}))
    }

    private func pass(_ seconds: TimeInterval) {
        date += seconds
        controller.refresh()
    }

    func testIdlePopoverShowsEveryControl() throws {
        let screen = try ScreenReader.read("popover idle", popover(Tracker(store: store)))
        assertShows(screen, [
            "Focus", "25:00", "Reset", "Start", "Skip", "Add a task", "Today",
            "0 sessions, 0 min", "Timer lengths", "Open at login", "Restart Cycle", "Export CSV", "Quit"
        ])
    }

    func testRunningPopoverCountsDownAndOffersPause() throws {
        controller.toggle()
        pass(30)
        let screen = try ScreenReader.read("popover running", popover(Tracker(store: store)))
        assertShows(screen, ["Focus", "24:30", "Pause"])
        XCTAssertFalse(screen.contains("Start"))
    }

    func testPopoverAfterFocusShowsBreakTaskAndStatistics() throws {
        let tracker = Tracker(store: store)
        controller.onCompletion = tracker.record
        tracker.addTask(titled: "Write report")
        controller.toggle()
        pass(1500)
        let screen = try ScreenReader.read("popover after focus", popover(tracker))
        assertShows(screen, ["Short Break", "05:00", "Write report", "1 session, 25 min"])
    }

    func testTaskRowsShowProgressAndRenameField() throws {
        let tracker = Tracker(store: store)
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        let row = TaskRow(task: task, isActive: true, tracker: tracker).frame(width: 268)
        assertShows(try ScreenReader.read("task row", row), ["Write report"])
        let renaming = TaskRow(task: task, isActive: true, tracker: tracker, draft: "Send report")
            .frame(width: 268)
        assertShows(try ScreenReader.read("task row renaming", renaming), ["Send report"])
    }

    func testPopoverShowsStorageError() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.fileURL)
        let tracker = Tracker(store: store)
        let screen = try ScreenReader.read("popover storage error", popover(tracker))
        let firstWord = try XCTUnwrap(tracker.storageError?.split(separator: " ").first)
        assertShows(screen, [String(firstWord)])
    }

    func testTimerLengthsShowConfiguredValues() throws {
        let configuration = TimerConfiguration(
            focusDuration: 50 * 60,
            shortBreakDuration: 7 * 60,
            longBreakDuration: 23 * 60,
            focusesPerLongBreak: 3
        )
        let form = TimerLengthsForm(configuration: configuration) { _ in }.frame(width: 268)
        assertShows(try ScreenReader.read("timer lengths", form), [
            "Focus: 50 min", "Short break: 7 min", "Long break: 23 min", "Long break after 3 sessions"
        ])
    }

    func testLoginItemAsksForApprovalWhenMacOSNeedsIt() throws {
        let toggle = LoginItemToggle(loginItem: loginItem(.needsApproval)).frame(width: 268)
        assertShows(try ScreenReader.read("login item", toggle), ["Open at login", "Allow in System Settings"])
    }

    func testMenuBarLabelFollowsTimer() throws {
        assertShows(try ScreenReader.read("menu bar idle", MenuBarLabel(controller: controller)), ["25:00"])
        controller.toggle()
        pass(61)
        assertShows(try ScreenReader.read("menu bar running", MenuBarLabel(controller: controller)), ["23:59"])
        pass(1439)
        assertShows(try ScreenReader.read("menu bar break", MenuBarLabel(controller: controller)), ["05:00"])
    }
}
