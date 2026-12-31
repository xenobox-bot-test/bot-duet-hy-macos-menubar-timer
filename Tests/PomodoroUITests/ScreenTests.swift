import AppKit
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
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
        defaults.removePersistentDomain(forName: folder.lastPathComponent)
    }

    private lazy var defaults = UserDefaults(suiteName: folder.lastPathComponent)!
    private lazy var goal = DailyGoal(defaults: defaults)
    private lazy var preferences = AppPreferences(defaults: defaults)

    private func backup(_ tracker: Tracker) -> BackupManager {
        BackupManager(
            controller: controller,
            tracker: tracker,
            configurationStore: ConfigurationStore(defaults: defaults),
            goal: goal,
            preferences: preferences,
            folder: folder
        )
    }

    private func popover(_ tracker: Tracker, maxHeight: CGFloat = 2000) -> TimerPopover {
        TimerPopover(
            controller: controller,
            tracker: tracker,
            goal: goal,
            maxHeight: maxHeight,
            openSettings: {}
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
            "0 sessions, 0 min", "Daily goal: off", "Focus by task", "Session log", "Restart Cycle", "Export CSV", "Settings", "Quit"
        ])
        XCTAssertFalse(screen.contains("Open at login"))
    }

    func testSettingsWindowShowsEverySetting() throws {
        let view = settings(maxHeight: 2000)
        print("[height] settings \(NSHostingView(rootView: view).fittingSize.height)")
        assertShows(try ScreenReader.read("settings", view), [
            "Timer settings", "Focus: 25 min", "Start breaks automatically", "Start focus automatically",
            "Menu bar", "Keep a small timer on screen", "Play a sound with alerts", "More alerts", "Pause focus when the screen locks", "Keep the screen on during focus", "Cover the screen during breaks", "Keep the streak over weekends", "Run shortcuts", "Open at login", "Keyboard shortcuts", "Back up", "Restore from a backup"
        ])
    }

    private func settings(maxHeight: CGFloat) -> SettingsView {
        SettingsView(
            controller: controller,
            configurationStore: ConfigurationStore(defaults: defaults),
            preferences: preferences,
            shortcuts: FocusShortcuts(app: ShortcutsApp(names: { [] }, run: { _ in }, runWhileQuitting: { _ in }), defaults: defaults),
            loginItem: loginItem(.off),
            backup: backup(Tracker(store: store)),
            maxHeight: maxHeight
        )
    }

    func testSettingsWindowStaysWithinTheScreenHeight() {
        let full = NSHostingView(rootView: settings(maxHeight: 2000)).fittingSize
        XCTAssertGreaterThan(full.height, 500)
        XCTAssertLessThan(full.height, 650)
        XCTAssertEqual(NSHostingView(rootView: settings(maxHeight: 400)).fittingSize, CGSize(width: full.width, height: 400))
    }

    func testPopoverStaysWithinTheScreenHeight() {
        let tracker = Tracker(store: store)
        let full = NSHostingView(rootView: popover(tracker)).fittingSize.height
        let limited = NSHostingView(rootView: popover(tracker, maxHeight: 400)).fittingSize.height
        print("[height] popover full \(full), limited \(limited)")
        XCTAssertGreaterThan(full, 500)
        XCTAssertLessThan(full, 650)
        XCTAssertEqual(limited, 400)
    }

    func testSmallScreenKeepsSettingsAndQuitInView() throws {
        let screen = try ScreenReader.read("popover small screen", popover(Tracker(store: store), maxHeight: 400))
        assertShows(screen, ["Focus", "25:00", "Restart Cycle", "Export CSV", "Settings", "Quit"])
        XCTAssertFalse(screen.contains("Session log"))
    }

    func testRunningPopoverCountsDownAndOffersPause() throws {
        controller.toggle()
        pass(30)
        let screen = try ScreenReader.read("popover running", popover(Tracker(store: store)))
        assertShows(screen, ["Focus", "24:30", "Pause"])
        XCTAssertFalse(screen.contains("Start"))
    }

    func testRunningPopoverShowsWhenTheSessionEnds() throws {
        let popover = popover(Tracker(store: store))
            .environment(\.timeZone, try XCTUnwrap(TimeZone(identifier: "Asia/Seoul")))
            .environment(\.locale, Locale(identifier: "en_US"))
        XCTAssertFalse(try ScreenReader.read("popover without end", popover).contains("Ends"))
        controller.toggle()
        assertShows(try ScreenReader.read("popover end", popover), ["Focus", "Ends at", "3:38"])
        controller.changeLength(byMinutes: 5)
        assertShows(try ScreenReader.read("popover later end", popover), ["Ends at", "3:43"])
        controller.toggle()
        XCTAssertFalse(try ScreenReader.read("popover paused end", popover).contains("Ends"))
    }

    func testSkippedFocusCanBeLoggedFromThePopover() throws {
        let tracker = Tracker(store: store)
        controller.onUnfinishedFocus = tracker.offerUnfinishedFocus
        controller.toggle()
        pass(720)
        controller.skip()
        assertShows(try ScreenReader.read("popover skipped focus", popover(tracker)), [
            "Short Break", "Focused for 12 min", "Add to log", "0 sessions, 0 min"
        ])
        tracker.logUnfinishedFocus(at: date)
        let logged = try ScreenReader.read("popover logged focus", popover(tracker))
        assertShows(logged, ["1 session, 12 min"])
        XCTAssertFalse(logged.contains("Focused for"))
    }

    func testRunningSessionIsExtendedAndShortenedOnScreen() throws {
        let popover = popover(Tracker(store: store))
        controller.toggle()
        pass(30)
        assertShows(try ScreenReader.read("popover before extending", popover), ["24:30", "-5 min", "+5 min"])
        controller.changeLength(byMinutes: 5)
        assertShows(try ScreenReader.read("popover extended", popover), ["29:30"])
        controller.changeLength(byMinutes: -5)
        controller.changeLength(byMinutes: -5)
        assertShows(try ScreenReader.read("popover shortened", popover), ["19:30"])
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

    func testPopoverShowsGoalProgressUntilAndPastTheTarget() throws {
        let tracker = Tracker(store: store)
        controller.onCompletion = tracker.record
        goal.setTarget(1)
        assertShows(try ScreenReader.read("goal not reached", popover(tracker)), ["Daily goal: 0 of 1 session"])
        for _ in 0..<3 {
            controller.toggle()
            pass(controller.timer.phaseDuration)
        }
        assertShows(try ScreenReader.read("goal passed", popover(tracker)), ["Daily goal: 2 of 1 session"])
    }

    func testTaskRowsShowProgressAndRenameField() throws {
        let tracker = Tracker(store: store)
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        let row = TaskRow(task: task, isActive: true, tracker: tracker).frame(width: 268)
        assertShows(try ScreenReader.read("task row", row), ["Write report"])
        let estimated = TaskItem(title: "Write report", completedFocuses: 5, estimatedFocuses: 4)
        let past = TaskRow(task: estimated, isActive: false, tracker: tracker).font(.title).frame(width: 268)
        let pastScreen = try ScreenReader.read("task row past estimate", past)
        assertShows(pastScreen, ["Write report"])
        XCTAssertNotNil(pastScreen.firstMatch(of: #/5.4/#), pastScreen)
        let renaming = TaskRow(task: task, isActive: true, tracker: tracker, draft: "Send report")
            .frame(width: 268)
        assertShows(try ScreenReader.read("task row renaming", renaming), ["Send report"])
    }

    func testDoneTasksStayFoldedUntilOpened() throws {
        let tracker = Tracker(store: store)
        tracker.addTask(titled: "Write report")
        for index in 1...12 {
            let task = try XCTUnwrap(tracker.addTask(titled: "Finished \(index)"))
            tracker.toggleDone(task.id)
        }
        tracker.forgetFinish()
        let folded = TaskListView(tracker: tracker).frame(width: 268)
        let opened = TaskListView(tracker: tracker, showsDone: true).frame(width: 268)
        let foldedScreen = try ScreenReader.read("tasks folded", folded)
        assertShows(foldedScreen, ["Write report", "Completed tasks: 12"])
        XCTAssertFalse(foldedScreen.contains("Finished"))
        XCTAssertFalse(foldedScreen.contains("Find a task"))
        assertShows(try ScreenReader.read("tasks opened", opened), ["Find a task", "Write report", "Completed tasks: 12", "Finished 1", "Delete all completed"])
        let foldedHeight = NSHostingView(rootView: folded).fittingSize.height
        let openedHeight = NSHostingView(rootView: opened).fittingSize.height
        print("[height] tasks folded \(foldedHeight), opened \(openedHeight)")
        XCTAssertLessThan(foldedHeight, 100)
        XCTAssertLessThan(openedHeight, foldedHeight + 217)
        let short = Tracker(store: TrackerStore(fileURL: folder.appending(path: "short.json")))
        short.addTask(titled: "Write report")
        short.toggleDone(try XCTUnwrap(short.addTask(titled: "Finished 1")).id)
        short.forgetFinish()
        let heights = [tracker, short].map { tracker in
            NSHostingView(rootView: TaskListView(tracker: tracker).frame(width: 268)).fittingSize.height
        }
        XCTAssertEqual(heights[0], heights[1])
    }

    func testPopoverTellsWhenTheSavedFileWasUnreadable() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.fileURL)
        let tracker = Tracker(store: store)
        assertShows(try ScreenReader.read("popover unreadable file", popover(tracker)), [
            "could not be read", "Show in Finder", "Dismiss"
        ])
        tracker.dismissUnreadableFileNotice()
        let screen = try ScreenReader.read("popover notice dismissed", popover(tracker))
        XCTAssertFalse(screen.contains("Show in Finder"))
    }

    func testRestoredBackupCanBeUndoneFromThePopover() throws {
        let tracker = Tracker(store: store)
        let manager = backup(tracker)
        let empty = manager.currentBackup()
        tracker.addTask(titled: "Write report")
        try manager.restore(empty)
        let view = BackupView(backup: manager).frame(width: 268)
        assertShows(try ScreenReader.read("backup restored", view), ["Back up", "Backup restored.", "Undo", "Dismiss"])
        try manager.undoRestore()
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Write report"])
        let undone = try ScreenReader.read("backup undone", view)
        assertShows(undone, ["Your earlier records are", "Dismiss"])
        XCTAssertFalse(undone.contains("Undo"))
        manager.dismissNotice()
        XCTAssertFalse(try ScreenReader.read("backup dismissed", view).contains("Dismiss"))
    }

    func testPopoverTellsWhenRecordsAreNotSaved() throws {
        XCTAssertTrue(FileManager.default.createFile(atPath: folder.path, contents: nil))
        let tracker = Tracker(store: store)
        tracker.addTask(titled: "Write report")
        XCTAssertNotNil(tracker.storageError)
        assertShows(try ScreenReader.read("popover not saved", popover(tracker)), ["Records are not saved yet"])
    }

    func testFocusByTaskListsEachTaskWithItsTime() throws {
        let tracker = Tracker(store: store)
        let report = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        let sessions = [report.id, report.id, nil, UUID()].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: date, taskID: $0)
        }
        let data = TrackerData(tasks: [report], sessions: sessions)
        let list = TaskFocusList(items: TaskFocus.breakdown(of: data, days: 1, endingAt: date)).frame(width: 268)
        assertShows(try ScreenReader.read("focus by task", list), [
            "Write report", "2 sessions, 50 min", "No task", "Deleted tasks", "1 session, 25 min"
        ])
        assertShows(try ScreenReader.read("focus by task empty", TaskFocusList(items: [])), ["No focus sessions yet"])
    }

    func testSessionLogListsSessionsAndOffersUndo() throws {
        let tracker = Tracker(store: store)
        tracker.addTask(titled: "Write report")
        controller.onCompletion = tracker.record
        for _ in 0..<2 {
            controller.toggle()
            pass(controller.timer.phaseDuration)
        }
        let log = SessionLogList(tracker: tracker, selection: SessionLogSelection()).frame(width: 268)
        assertShows(try ScreenReader.read("session log", log), ["Focus", "Write report", "25 min", "Short Break", "5 min"])
        tracker.removeSession(at: 0)
        let afterRemoval = try ScreenReader.read("session log after removal", log)
        assertShows(afterRemoval, ["Session deleted", "Undo", "Short Break"])
        XCTAssertFalse(afterRemoval.contains("Write report"))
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
            "Focus: 50 min", "Short break: 7 min", "Long break: 23 min", "Long break after 3 sessions",
            "Start breaks automatically", "Start focus automatically"
        ])
    }

    func testLoginItemAsksForApprovalWhenMacOSNeedsIt() throws {
        let toggle = LoginItemToggle(loginItem: loginItem(.needsApproval)).frame(width: 268)
        assertShows(try ScreenReader.read("login item", toggle), ["Open at login", "Allow in System Settings"])
    }

    private func menuBarLabel(_ tracker: Tracker) -> MenuBarLabel {
        MenuBarLabel(controller: controller, tracker: tracker, preferences: preferences)
    }

    func testMenuBarLabelShowsTheChosenContent() throws {
        let tracker = Tracker(store: store)
        preferences.setMenuBarContent(.task)
        assertShows(try ScreenReader.read("menu bar without task", menuBarLabel(tracker)), ["25:00"])
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        assertShows(try ScreenReader.read("menu bar task", menuBarLabel(tracker)), ["25:00", "Write report"])
        tracker.renameTask(task.id, to: "Write the quarterly report for the board")
        let long = try ScreenReader.read("menu bar long task", menuBarLabel(tracker))
        assertShows(long, ["25:00", "Write the quarterly"])
        XCTAssertFalse(long.contains("report"))
        XCTAssertLessThan(NSHostingView(rootView: menuBarLabel(tracker)).fittingSize.width, 240)
        controller.toggle()
        pass(1500)
        let onBreak = try ScreenReader.read("menu bar task on break", menuBarLabel(tracker))
        assertShows(onBreak, ["05:00"])
        XCTAssertFalse(onBreak.contains("Write"))
        preferences.setMenuBarContent(.icon)
        XCTAssertFalse(try ScreenReader.read("menu bar icon", menuBarLabel(tracker)).contains("05:00"))
    }

    func testMenuBarLabelCanLeaveOutTheSeconds() throws {
        let tracker = Tracker(store: store)
        preferences.setMenuBarContent(.minutesLeft)
        controller.toggle()
        pass(61)
        let running = try ScreenReader.read("menu bar minutes", menuBarLabel(tracker))
        assertShows(running, ["24 min"])
        XCTAssertFalse(running.contains(":"))
        let width = NSHostingView(rootView: menuBarLabel(tracker)).fittingSize.width
        pass(30)
        XCTAssertEqual(NSHostingView(rootView: menuBarLabel(tracker)).fittingSize.width, width)
        assertShows(try ScreenReader.read("menu bar same minute", menuBarLabel(tracker)), ["24 min"])
    }

    func testMenuBarLabelCanShowWhenThePhaseEnds() throws {
        let tracker = Tracker(store: store)
        preferences.setMenuBarContent(.endTime)
        func label(_ zone: String) -> some View {
            menuBarLabel(tracker)
                .environment(\.locale, Locale(identifier: "en_US"))
                .environment(\.timeZone, TimeZone(identifier: zone)!)
        }
        assertShows(try ScreenReader.read("menu bar end idle", label("UTC")), ["25:00"])
        controller.toggle()
        assertShows(try ScreenReader.read("menu bar end", label("UTC")), ["Until 6:38"])
        assertShows(try ScreenReader.read("menu bar end in Seoul", label("Asia/Seoul")), ["Until 3:38"])
        pass(60)
        controller.toggle()
        assertShows(try ScreenReader.read("menu bar end paused", label("UTC")), ["24:00"])
    }

    func testMenuBarLabelFollowsTimer() throws {
        let tracker = Tracker(store: store)
        tracker.addTask(titled: "Write report")
        assertShows(try ScreenReader.read("menu bar idle", menuBarLabel(tracker)), ["25:00"])
        controller.toggle()
        pass(61)
        assertShows(try ScreenReader.read("menu bar running", menuBarLabel(tracker)), ["23:59"])
        pass(1439)
        assertShows(try ScreenReader.read("menu bar break", menuBarLabel(tracker)), ["05:00"])
    }
}
