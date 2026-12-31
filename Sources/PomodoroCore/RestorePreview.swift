import Foundation

public struct RestorePreview: Equatable, Sendable {
    public enum Setting: Equatable, Sendable {
        case timer
        case dailyGoal
        case menuBar
        case alertSound
        case warningBeforeEnd
        case reminderAfterBreak
        case reminderWhenPaused
        case reminderOfDueTasks
        case daySummary
        case pauseWhenLocked
        case screenOn
        case breakScreen
        case focusSound
        case streakOverWeekends
        case floatingTimer
        case floatingTimerSize
        case globalShortcut

        func name(in strings: Strings) -> String {
            switch self {
            case .timer: return strings("Timer settings")
            case .dailyGoal: return strings("Daily goal")
            case .menuBar: return strings("Menu bar")
            case .alertSound: return strings("Play a sound with alerts")
            case .warningBeforeEnd: return strings("Alert 1 minute before focus ends")
            case .reminderAfterBreak: return strings("Remind me 5 minutes after a break")
            case .reminderWhenPaused: return strings("Remind me after a 10-minute pause")
            case .reminderOfDueTasks: return strings("Remind me at 9 AM of tasks due")
            case .daySummary: return strings("Sum up the day at 6 PM")
            case .pauseWhenLocked: return strings("Pause focus when the screen locks")
            case .screenOn: return strings("Keep the screen on during focus")
            case .breakScreen: return strings("Cover the screen during breaks")
            case .focusSound: return strings("Soft noise during focus")
            case .streakOverWeekends: return strings("Keep the streak over weekends")
            case .floatingTimer: return strings("Keep a small timer on screen")
            case .floatingTimerSize: return strings("Size of the small timer")
            case .globalShortcut: return strings("Shortcuts for any app")
            }
        }
    }

    public struct Counts: Equatable, Sendable {
        public let now: Int
        public let inFile: Int
    }

    public let backup: Backup
    public let taskCounts: Counts
    public let sessionCounts: Counts
    public let removedTasks: Int
    public let removedSessions: Int
    public let changedSettings: [Setting]
    public let isUnchanged: Bool
    public let timerIsRunning: Bool

    init(of backup: Backup, replacing current: Backup, timerIsRunning: Bool) {
        self.backup = backup
        self.timerIsRunning = timerIsRunning
        let (old, new) = (current.records, backup.records)
        taskCounts = Counts(now: old.tasks.count, inFile: new.tasks.count)
        sessionCounts = Counts(now: old.sessions.count, inFile: new.sessions.count)
        removedTasks = Set(old.tasks.map(\.id)).subtracting(new.tasks.map(\.id)).count
        var remaining = Dictionary(new.sessions.map { ($0, 1) }, uniquingKeysWith: +)
        removedSessions = old.sessions.filter { session in
            guard let count = remaining[session], count > 0 else { return true }
            remaining[session] = count - 1
            return false
        }.count
        let (before, after) = (current.settings, backup.settings)
        changedSettings = [
            before.timer == after.timer ? nil : .timer,
            before.dailyGoal == after.dailyGoal ? nil : .dailyGoal,
            before.menuBarContent == after.menuBarContent ? nil : .menuBar,
            before.playsAlertSound == after.playsAlertSound ? nil : .alertSound,
            before.warnsBeforeEnd == after.warnsBeforeEnd ?? before.warnsBeforeEnd ? nil : .warningBeforeEnd,
            before.remindsAfterBreak == after.remindsAfterBreak ?? before.remindsAfterBreak ? nil : .reminderAfterBreak,
            before.remindsWhenPaused == after.remindsWhenPaused ?? before.remindsWhenPaused ? nil : .reminderWhenPaused,
            before.remindsOfDueTasks == after.remindsOfDueTasks ?? before.remindsOfDueTasks ? nil : .reminderOfDueTasks,
            before.sumsUpTheDay == after.sumsUpTheDay ?? before.sumsUpTheDay ? nil : .daySummary,
            before.pausesWhenLocked == after.pausesWhenLocked ?? before.pausesWhenLocked ? nil : .pauseWhenLocked,
            before.keepsScreenOn == after.keepsScreenOn ?? before.keepsScreenOn ? nil : .screenOn,
            before.coversScreenOnBreaks == after.coversScreenOnBreaks ?? before.coversScreenOnBreaks ? nil : .breakScreen,
            before.playsFocusSound == after.playsFocusSound ?? before.playsFocusSound
                && before.focusSoundLevel == after.focusSoundLevel ?? before.focusSoundLevel
                ? nil : .focusSound,
            before.keepsStreakOverWeekends == after.keepsStreakOverWeekends ?? before.keepsStreakOverWeekends
                ? nil : .streakOverWeekends,
            before.showsFloatingTimer == after.showsFloatingTimer ?? before.showsFloatingTimer ? nil : .floatingTimer,
            before.showsLargeFloatingTimer == after.showsLargeFloatingTimer ?? before.showsLargeFloatingTimer
                ? nil : .floatingTimerSize,
            before.usesGlobalShortcut == after.usesGlobalShortcut ?? before.usesGlobalShortcut
                && before.timerShortcut == after.timerShortcut ?? before.timerShortcut
                && before.taskShortcut == after.taskShortcut ?? before.taskShortcut
                ? nil : .globalShortcut
        ].compactMap { $0 }
        isUnchanged = changedSettings.isEmpty
            && old.tasks == new.tasks
            && old.sessions == new.sessions
            && old.activeTaskID == new.activeTaskID
    }

    public func summary(in strings: Strings = .main, locale: Locale = .autoupdatingCurrent) -> [String] {
        let savedAt = backup.savedAt.formatted(
            Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale)
        )
        var lines = [
            strings("Saved: \(savedAt)"),
            strings("Tasks: \(taskCounts.now) now, \(taskCounts.inFile) in the file"),
            strings("Sessions: \(sessionCounts.now) now, \(sessionCounts.inFile) in the file")
        ]
        if removedTasks + removedSessions > 0 {
            lines.append(strings("Only here now and will be removed: tasks \(removedTasks), sessions \(removedSessions)"))
        }
        if !changedSettings.isEmpty {
            let names = changedSettings.map { $0.name(in: strings) }.joined(separator: ", ")
            lines.append(strings("Settings that change: \(names)"))
        }
        if timerIsRunning { lines.append(strings("The timer keeps running.")) }
        lines.append(strings("Your current records and settings are kept in a separate file, so you can undo this."))
        return lines
    }
}
