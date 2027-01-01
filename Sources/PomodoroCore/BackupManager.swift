import Foundation
import Observation

@MainActor
@Observable
public final class BackupManager {
    public enum Notice: Equatable {
        case restored(previous: URL)
        case undone
    }

    public private(set) var notice: Notice?

    @ObservationIgnored private let controller: TimerController
    @ObservationIgnored private let tracker: Tracker
    @ObservationIgnored private let configurationStore: ConfigurationStore
    @ObservationIgnored private let goal: DailyGoal
    @ObservationIgnored private let preferences: AppPreferences
    @ObservationIgnored private let folder: URL

    public init(
        controller: TimerController,
        tracker: Tracker,
        configurationStore: ConfigurationStore,
        goal: DailyGoal,
        preferences: AppPreferences,
        folder: URL
    ) {
        self.controller = controller
        self.tracker = tracker
        self.configurationStore = configurationStore
        self.goal = goal
        self.preferences = preferences
        self.folder = folder
    }

    public func currentBackup() -> Backup {
        Backup(
            savedAt: controller.now,
            records: tracker.data,
            settings: Backup.Settings(
                timer: controller.timer.configuration,
                dailyGoal: goal.target,
                menuBarContent: preferences.menuBarContent,
                playsAlertSound: preferences.playsAlertSound,
                warnsBeforeEnd: preferences.warnsBeforeEnd,
                remindsAfterBreak: preferences.remindsAfterBreak,
                remindsWhenPaused: preferences.remindsWhenPaused,
                remindsOfDueTasks: preferences.remindsOfDueTasks,
                pausesWhenLocked: preferences.pausesWhenLocked,
                keepsScreenOn: preferences.keepsScreenOn,
                coversScreenOnBreaks: preferences.coversScreenOnBreaks,
                playsFocusSound: preferences.playsFocusSound,
                keepsStreakOverWeekends: preferences.keepsStreakOverWeekends,
                showsFloatingTimer: preferences.showsFloatingTimer,
                showsLargeFloatingTimer: preferences.showsLargeFloatingTimer,
                usesGlobalShortcut: preferences.usesGlobalShortcut,
                timerShortcut: preferences.keys(for: .timer),
                taskShortcut: preferences.keys(for: .task),
                focusSoundLevel: preferences.focusSoundLevel,
                sumsUpTheDay: preferences.sumsUpTheDay
            )
        )
    }

    public func preview(of fileContents: Data) throws -> RestorePreview {
        RestorePreview(
            of: try Backup(fileContents: fileContents),
            replacing: currentBackup(),
            timerIsRunning: controller.timer.isRunning
        )
    }

    public func restore(_ backup: Backup) throws {
        notice = .restored(previous: try replaceEverything(with: backup))
    }

    public func undoRestore() throws {
        guard case .restored(let previous) = notice else { return }
        guard let contents = try? Data(contentsOf: previous) else { throw BackupError.unreadable }
        _ = try replaceEverything(with: Backup(fileContents: contents))
        notice = .undone
    }

    public func dismissNotice() {
        notice = nil
    }

    private func replaceEverything(with backup: Backup) throws -> URL {
        controller.refresh()
        let previous = try keepCurrentRecords()
        tracker.replaceData(with: backup.records, keepsFocusTask: controller.timer.status != .idle)
        controller.updateConfiguration(backup.settings.timer)
        configurationStore.save(backup.settings.timer)
        goal.setTarget(backup.settings.dailyGoal)
        preferences.setMenuBarContent(backup.settings.menuBarContent)
        preferences.setPlaysAlertSound(backup.settings.playsAlertSound)
        if let warns = backup.settings.warnsBeforeEnd { preferences.setWarnsBeforeEnd(warns) }
        if let reminds = backup.settings.remindsAfterBreak { preferences.setRemindsAfterBreak(reminds) }
        if let reminds = backup.settings.remindsWhenPaused { preferences.setRemindsWhenPaused(reminds) }
        if let reminds = backup.settings.remindsOfDueTasks { preferences.setRemindsOfDueTasks(reminds) }
        if let sumsUp = backup.settings.sumsUpTheDay { preferences.setSumsUpTheDay(sumsUp) }
        if let pauses = backup.settings.pausesWhenLocked { preferences.setPausesWhenLocked(pauses) }
        if let keeps = backup.settings.keepsScreenOn { preferences.setKeepsScreenOn(keeps) }
        if let covers = backup.settings.coversScreenOnBreaks { preferences.setCoversScreenOnBreaks(covers) }
        if let plays = backup.settings.playsFocusSound { preferences.setPlaysFocusSound(plays) }
        if let level = backup.settings.focusSoundLevel { preferences.setFocusSoundLevel(level) }
        if let keeps = backup.settings.keepsStreakOverWeekends { preferences.setKeepsStreakOverWeekends(keeps) }
        if let shows = backup.settings.showsFloatingTimer { preferences.setShowsFloatingTimer(shows) }
        if let isLarge = backup.settings.showsLargeFloatingTimer { preferences.setShowsLargeFloatingTimer(isLarge) }
        if let uses = backup.settings.usesGlobalShortcut { preferences.setUsesGlobalShortcut(uses) }
        if let keys = backup.settings.timerShortcut { preferences.setKeys(keys, for: .timer) }
        if let keys = backup.settings.taskShortcut { preferences.setKeys(keys, for: .task) }
        return previous
    }

    private func keepCurrentRecords() throws -> URL {
        let file = folder.appending(path: "before-restore-\(UUID().uuidString).json")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try currentBackup().fileContents().write(to: file, options: .atomic)
            _ = try Backup(fileContents: Data(contentsOf: file))
        } catch {
            throw BackupError.currentRecordsNotKept
        }
        return file
    }
}
