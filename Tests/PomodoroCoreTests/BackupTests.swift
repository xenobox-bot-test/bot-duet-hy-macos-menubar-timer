import XCTest
@testable import PomodoroCore

@MainActor
final class BackupTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var folders: [URL] = []

    @MainActor
    private struct App {
        let model: AppModel
        let backup: BackupManager
        let goal: DailyGoal
        let preferences: AppPreferences
        let defaults: UserDefaults
        let folder: URL

        var controller: TimerController { model.controller }
        var tracker: Tracker { model.tracker }

        func files() throws -> [String] {
            guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
            return try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        }
    }

    override func tearDown() async throws {
        for folder in folders {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: folder)
            UserDefaults.standard.removePersistentDomain(forName: folder.lastPathComponent)
        }
    }

    private func launch(in existing: URL? = nil) -> App {
        let folder = existing ?? FileManager.default.temporaryDirectory
            .appending(path: "BackupTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        if existing == nil { folders.append(folder) }
        let defaults = UserDefaults(suiteName: folder.lastPathComponent)!
        let settings = ConfigurationStore(defaults: defaults)
        let model = AppModel(
            controller: TimerController(
                configuration: settings.load(),
                timeSource: TimeSource(
                    date: { [unowned self] in self.date },
                    uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
                )
            ),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            saveTimer: { _ in },
            postAlert: { _ in },
            setKeepAwake: { _ in }
        )
        let goal = DailyGoal(defaults: defaults)
        let preferences = AppPreferences(defaults: defaults)
        let backup = BackupManager(
            controller: model.controller,
            tracker: model.tracker,
            configurationStore: settings,
            goal: goal,
            preferences: preferences,
            folder: folder
        )
        return App(
            model: model, backup: backup, goal: goal, preferences: preferences, defaults: defaults, folder: folder
        )
    }

    private func pass(_ seconds: TimeInterval, _ app: App) {
        date += seconds
        app.model.tick()
    }

    private func focus(_ app: App) {
        while app.controller.timer.phase != .focus { app.controller.skip() }
        app.controller.toggle()
        pass(app.controller.timer.phaseDuration, app)
    }

    private func change(_ app: App) {
        let configuration = TimerConfiguration(
            focusDuration: 3000,
            shortBreakDuration: 420,
            longBreakDuration: 1200,
            focusesPerLongBreak: 3,
            startsBreaksAutomatically: true
        )
        app.controller.updateConfiguration(configuration)
        ConfigurationStore(defaults: app.defaults).save(configuration)
        app.goal.setTarget(6)
        app.preferences.setMenuBarContent(.task)
        app.preferences.setPlaysAlertSound(false)
        app.preferences.setWarnsBeforeEnd(true)
        app.preferences.setRemindsAfterBreak(true)
        app.preferences.setRemindsWhenPaused(true)
        app.preferences.setRemindsOfDueTasks(true)
        app.preferences.setSumsUpTheDay(true)
        app.preferences.setPausesWhenLocked(true)
        app.preferences.setKeepsScreenOn(true)
        app.preferences.setCoversScreenOnBreaks(true)
        app.preferences.setPlaysFocusSound(true)
        app.preferences.setFocusSoundLevel(.quiet)
        app.preferences.setKeepsStreakOverWeekends(true)
        app.preferences.setShowsFloatingTimer(true)
        app.preferences.setShowsLargeFloatingTimer(true)
        app.preferences.setUsesGlobalShortcut(false)
        if let keys = ShortcutKeys(keyCode: 40, modifiers: [.control, .command], characters: "k") {
            app.preferences.setKeys(keys, for: .timer)
        }
        if let keys = ShortcutKeys(keyCode: 49, modifiers: [.control, .option], characters: " ") {
            app.preferences.setKeys(keys, for: .task)
        }
    }

    func testBackupBringsEverythingToAnotherMac() throws {
        let old = launch()
        let report = try XCTUnwrap(old.tracker.addTask(titled: "보고서"))
        let mail = try XCTUnwrap(old.tracker.addTask(titled: "Mail"))
        old.tracker.setEstimate(3, for: report.id)
        focus(old)
        old.tracker.toggleDone(mail.id)
        change(old)
        let contents = try old.backup.currentBackup().fileContents()

        let new = launch()
        try new.backup.restore(new.backup.preview(of: contents).backup)
        let relaunched = launch(in: new.folder)
        for app in [new, relaunched] {
            XCTAssertEqual(app.tracker.data.tasks, old.tracker.data.tasks)
            XCTAssertEqual(app.tracker.data.sessions, old.tracker.data.sessions)
            XCTAssertEqual(app.tracker.activeTask?.title, "보고서")
            XCTAssertEqual(app.controller.timer.configuration, old.controller.timer.configuration)
            XCTAssertEqual(app.goal.target, 6)
            XCTAssertEqual(app.preferences.menuBarContent, .task)
            XCTAssertFalse(app.preferences.playsAlertSound)
            XCTAssertTrue(app.preferences.warnsBeforeEnd)
            XCTAssertTrue(app.preferences.remindsAfterBreak)
            XCTAssertTrue(app.preferences.pausesWhenLocked)
            XCTAssertTrue(app.preferences.remindsWhenPaused)
            XCTAssertTrue(app.preferences.remindsOfDueTasks)
            XCTAssertTrue(app.preferences.sumsUpTheDay)
            XCTAssertTrue(app.preferences.keepsScreenOn)
            XCTAssertTrue(app.preferences.coversScreenOnBreaks)
            XCTAssertTrue(app.preferences.playsFocusSound)
            XCTAssertEqual(app.preferences.focusSoundLevel, .quiet)
            XCTAssertTrue(app.preferences.keepsStreakOverWeekends)
            XCTAssertTrue(app.preferences.showsFloatingTimer)
            XCTAssertTrue(app.preferences.showsLargeFloatingTimer)
            XCTAssertFalse(app.preferences.usesGlobalShortcut)
            XCTAssertEqual(app.preferences.keys(for: .timer).text, "⌃⌘K")
            XCTAssertEqual(app.preferences.keys(for: .task).text, "⌃⌥Space")
        }
    }

    func testPreviewTellsWhatChangesAndChangesNothing() throws {
        let app = launch()
        let kept = try XCTUnwrap(app.tracker.addTask(titled: "Kept"))
        focus(app)
        let contents = try app.backup.currentBackup().fileContents()
        XCTAssertTrue(try app.backup.preview(of: contents).isUnchanged)
        app.tracker.addTask(titled: "Only here")
        focus(app)
        focus(app)
        change(app)
        let before = app.backup.currentBackup()
        let files = try app.files()

        let preview = try app.backup.preview(of: contents)
        XCTAssertFalse(preview.isUnchanged)
        XCTAssertEqual(preview.backup.records.tasks.map(\.id), [kept.id])
        XCTAssertEqual(preview.changedSettings, [.timer, .dailyGoal, .menuBar, .alertSound, .warningBeforeEnd, .reminderAfterBreak, .reminderWhenPaused, .reminderOfDueTasks, .daySummary, .pauseWhenLocked, .screenOn, .breakScreen, .focusSound, .streakOverWeekends, .floatingTimer, .floatingTimerSize, .globalShortcut])
        let lines = preview.summary(locale: Locale(identifier: "en_US"))
        XCTAssertEqual(Array(lines[1...]), [
            "Tasks: 2 now, 1 in the file",
            "Sessions: 3 now, 1 in the file",
            "Only here now and will be removed: tasks 1, sessions 2",
            "Settings that change: Timer settings, Daily goal, Menu bar, Play a sound with alerts, Alert 1 minute before focus ends, Remind me 5 minutes after a break, Remind me after a 10-minute pause, Remind me at 9 AM of tasks due, Sum up the day at 6 PM, Pause focus when the screen locks, Keep the screen on during focus, Cover the screen during breaks, Soft noise during focus, Keep the streak over weekends, Keep a small timer on screen, Size of the small timer, Shortcuts for any app",
            "Your current records and settings are kept in a separate file, so you can undo this."
        ])
        XCTAssertEqual(app.backup.currentBackup(), before)
        XCTAssertEqual(try app.files(), files)
    }

    func testOlderBackupWithoutNewSettingsKeepsTheCurrentChoices() throws {
        let app = launch()
        let current = app.backup.currentBackup()
        let older = Backup(savedAt: current.savedAt, records: current.records, settings: Backup.Settings(
            timer: current.settings.timer,
            dailyGoal: current.settings.dailyGoal,
            menuBarContent: current.settings.menuBarContent,
            playsAlertSound: current.settings.playsAlertSound
        ))
        let contents = try older.fileContents()
        XCTAssertFalse(String(decoding: contents, as: UTF8.self).contains("warnsBeforeEnd"))
        app.preferences.setWarnsBeforeEnd(true)
        app.preferences.setRemindsAfterBreak(true)
        app.preferences.setRemindsWhenPaused(true)
        app.preferences.setRemindsOfDueTasks(true)
        app.preferences.setSumsUpTheDay(true)
        app.preferences.setPausesWhenLocked(true)
        app.preferences.setKeepsScreenOn(true)
        app.preferences.setCoversScreenOnBreaks(true)
        app.preferences.setPlaysFocusSound(true)
        app.preferences.setFocusSoundLevel(.quiet)
        app.preferences.setKeepsStreakOverWeekends(true)
        app.preferences.setShowsFloatingTimer(true)
        app.preferences.setShowsLargeFloatingTimer(true)
        app.preferences.setUsesGlobalShortcut(false)
        let preview = try app.backup.preview(of: contents)
        XCTAssertTrue(preview.isUnchanged)
        try app.backup.restore(preview.backup)
        XCTAssertTrue(app.preferences.warnsBeforeEnd)
        XCTAssertTrue(app.preferences.remindsAfterBreak)
        XCTAssertTrue(app.preferences.pausesWhenLocked)
        XCTAssertTrue(app.preferences.remindsWhenPaused)
        XCTAssertTrue(app.preferences.remindsOfDueTasks)
        XCTAssertTrue(app.preferences.sumsUpTheDay)
        XCTAssertTrue(app.preferences.keepsScreenOn)
        XCTAssertTrue(app.preferences.coversScreenOnBreaks)
        XCTAssertTrue(app.preferences.playsFocusSound)
        XCTAssertEqual(app.preferences.focusSoundLevel, .quiet)
        XCTAssertTrue(app.preferences.keepsStreakOverWeekends)
        XCTAssertTrue(app.preferences.showsFloatingTimer)
        XCTAssertTrue(app.preferences.showsLargeFloatingTimer)
        XCTAssertFalse(app.preferences.usesGlobalShortcut)
    }

    func testDamagedFilesAreRefusedAndChangeNothing() throws {
        let app = launch()
        app.tracker.addTask(titled: "Write report")
        focus(app)
        let before = app.backup.currentBackup()
        let files = try app.files()
        let good = try before.fileContents()
        let text = String(decoding: good, as: UTF8.self)
        func edited(_ old: String, _ new: String) -> Data {
            XCTAssertTrue(text.contains(old), old)
            return Data(text.replacingOccurrences(of: old, with: new).utf8)
        }
        let task = TaskItem(title: "Twice")
        let twice = Backup(savedAt: date, records: TrackerData(tasks: [task, task]), settings: before.settings)
        let damaged = [
            Data(),
            Data("not json".utf8),
            good.dropLast(20),
            try JSONEncoder().encode(app.tracker.data),
            try twice.fileContents(),
            edited("\"format\" : 1", "\"format\" : 0"),
            edited("\"duration\" : 1500", "\"duration\" : -1"),
            edited("\"duration\" : 1500", "\"duration\" : 1e300"),
            edited("\"focusDuration\" : 1500", "\"focusDuration\" : 1e300"),
            edited("\"focusesPerLongBreak\" : 4", "\"focusesPerLongBreak\" : 100000"),
            edited("\"completedFocuses\" : 1", "\"completedFocuses\" : -5")
        ]
        for (index, contents) in damaged.enumerated() {
            XCTAssertThrowsError(try app.backup.preview(of: contents), "file \(index)") {
                XCTAssertEqual($0 as? BackupError, .unreadable)
            }
        }
        XCTAssertEqual(app.backup.currentBackup(), before)
        XCTAssertEqual(try app.files(), files)
        XCTAssertNil(app.backup.notice)
    }

    func testNewerFormatIsRefusedEvenWhenItsContentsAreUnknown() throws {
        let app = launch()
        for contents in [#"{"format":2}"#, #"{"format":2,"records":[1,2],"settings":"new"}"#] {
            XCTAssertThrowsError(try app.backup.preview(of: Data(contents.utf8))) {
                XCTAssertEqual($0 as? BackupError, .newerFormat)
            }
        }
    }

    func testRunningFocusGoesOnAndIsCreditedToItsTask() throws {
        let app = launch()
        let report = try XCTUnwrap(app.tracker.addTask(titled: "Write report"))
        let mail = try XCTUnwrap(app.tracker.addTask(titled: "Mail"))
        app.tracker.selectTask(mail.id)
        let saved = app.backup.currentBackup()
        app.tracker.selectTask(report.id)
        change(app)
        app.controller.toggle()
        pass(600, app)
        let timer = app.controller.timer
        XCTAssertTrue(try app.backup.preview(of: saved.fileContents()).timerIsRunning)
        try app.backup.restore(saved)
        XCTAssertEqual(app.controller.timer.status, timer.status)
        XCTAssertEqual(app.controller.remainingText, "40:00")
        XCTAssertEqual(app.tracker.activeTask?.id, mail.id)
        pass(2400, app)
        XCTAssertEqual(app.tracker.data.sessions.map(\.taskID), [report.id])
        XCTAssertEqual(app.tracker.data.sessions.map(\.duration), [3000])
        XCTAssertEqual(app.tracker.data.tasks.map(\.completedFocuses), [1, 0])
        XCTAssertEqual(app.controller.remainingText, "05:00")
        XCTAssertFalse(app.controller.timer.isRunning)
    }

    func testRunningFocusIsKeptWithoutATaskWhenTheBackupLacksIt() throws {
        let app = launch()
        let empty = app.backup.currentBackup()
        app.tracker.addTask(titled: "Write report")
        app.controller.toggle()
        pass(600, app)
        app.controller.toggle()
        try app.backup.restore(empty)
        XCTAssertEqual(app.controller.timer.status, .paused(remaining: 900))
        app.controller.toggle()
        pass(900, app)
        XCTAssertEqual(app.tracker.data.sessions.map(\.duration), [1500])
        XCTAssertEqual(app.tracker.data.sessions.map(\.taskID), [nil])
    }

    func testUndoBringsBackTheEarlierRecordsAndKeepsTheRest() throws {
        let app = launch()
        let empty = app.backup.currentBackup()
        app.tracker.addTask(titled: "Write report")
        focus(app)
        change(app)
        let before = app.backup.currentBackup()
        try app.backup.restore(empty)
        XCTAssertEqual(app.tracker.data.tasks, [])
        XCTAssertEqual(app.goal.target, 0)
        app.tracker.addTask(titled: "Added after restoring")
        try app.backup.undoRestore()
        XCTAssertEqual(app.backup.currentBackup().records, before.records)
        XCTAssertEqual(app.backup.currentBackup().settings, before.settings)
        XCTAssertEqual(app.backup.notice, .undone)
        let kept = try app.files().filter { $0.hasPrefix("before-restore-") }.map {
            try Backup(fileContents: Data(contentsOf: app.folder.appending(path: $0))).records.tasks.map(\.title)
        }
        XCTAssertEqual(Set(kept), [["Write report"], ["Added after restoring"]])
    }

    func testNothingChangesWhenTheCurrentRecordsCannotBeKept() throws {
        let app = launch()
        let empty = app.backup.currentBackup()
        app.tracker.addTask(titled: "Write report")
        change(app)
        let before = app.backup.currentBackup()
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: app.folder.path)
        XCTAssertThrowsError(try app.backup.restore(empty)) {
            XCTAssertEqual($0 as? BackupError, .currentRecordsNotKept)
        }
        XCTAssertEqual(app.backup.currentBackup(), before)
        XCTAssertNil(app.backup.notice)
    }
}
