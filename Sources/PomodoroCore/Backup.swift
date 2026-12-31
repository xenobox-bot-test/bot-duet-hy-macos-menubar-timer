import Foundation

public enum BackupError: Error, Equatable {
    case unreadable
    case newerFormat
    case currentRecordsNotKept

    public func message(in strings: Strings = .main) -> String {
        switch self {
        case .unreadable:
            return strings("This file is not a backup or is damaged. Nothing was changed.")
        case .newerFormat:
            return strings("This backup was made by a newer version of the app. Nothing was changed.")
        case .currentRecordsNotKept:
            return strings("Your current records could not be kept in a separate file, so nothing was changed.")
        }
    }
}

public struct Backup: Codable, Equatable, Sendable {
    public struct Settings: Codable, Equatable, Sendable {
        public let timer: TimerConfiguration
        public let dailyGoal: Int
        public let menuBarContent: MenuBarContent
        public let playsAlertSound: Bool
        public let warnsBeforeEnd: Bool?
        public let remindsAfterBreak: Bool?
        public let remindsWhenPaused: Bool?
        public let remindsOfDueTasks: Bool?
        public let pausesWhenLocked: Bool?
        public let keepsScreenOn: Bool?
        public let coversScreenOnBreaks: Bool?
        public let playsFocusSound: Bool?
        public let keepsStreakOverWeekends: Bool?
        public let showsFloatingTimer: Bool?
        public let showsLargeFloatingTimer: Bool?
        public let usesGlobalShortcut: Bool?
        public let timerShortcut: ShortcutKeys?
        public let taskShortcut: ShortcutKeys?
        public let focusSoundLevel: FocusSoundLevel?
        public let sumsUpTheDay: Bool?

        public init(
            timer: TimerConfiguration,
            dailyGoal: Int,
            menuBarContent: MenuBarContent,
            playsAlertSound: Bool,
            warnsBeforeEnd: Bool? = nil,
            remindsAfterBreak: Bool? = nil,
            remindsWhenPaused: Bool? = nil,
            remindsOfDueTasks: Bool? = nil,
            pausesWhenLocked: Bool? = nil,
            keepsScreenOn: Bool? = nil,
            coversScreenOnBreaks: Bool? = nil,
            playsFocusSound: Bool? = nil,
            keepsStreakOverWeekends: Bool? = nil,
            showsFloatingTimer: Bool? = nil,
            showsLargeFloatingTimer: Bool? = nil,
            usesGlobalShortcut: Bool? = nil,
            timerShortcut: ShortcutKeys? = nil,
            taskShortcut: ShortcutKeys? = nil,
            focusSoundLevel: FocusSoundLevel? = nil,
            sumsUpTheDay: Bool? = nil
        ) {
            self.timer = timer
            self.dailyGoal = dailyGoal
            self.menuBarContent = menuBarContent
            self.playsAlertSound = playsAlertSound
            self.warnsBeforeEnd = warnsBeforeEnd
            self.remindsAfterBreak = remindsAfterBreak
            self.remindsWhenPaused = remindsWhenPaused
            self.remindsOfDueTasks = remindsOfDueTasks
            self.pausesWhenLocked = pausesWhenLocked
            self.keepsScreenOn = keepsScreenOn
            self.coversScreenOnBreaks = coversScreenOnBreaks
            self.playsFocusSound = playsFocusSound
            self.keepsStreakOverWeekends = keepsStreakOverWeekends
            self.showsFloatingTimer = showsFloatingTimer
            self.showsLargeFloatingTimer = showsLargeFloatingTimer
            self.usesGlobalShortcut = usesGlobalShortcut
            self.timerShortcut = timerShortcut
            self.taskShortcut = taskShortcut
            self.focusSoundLevel = focusSoundLevel
            self.sumsUpTheDay = sumsUpTheDay
        }
    }

    private struct Header: Decodable {
        let format: Int
    }

    static let currentFormat = 1

    public let format: Int
    public let savedAt: Date
    public let records: TrackerData
    public let settings: Settings

    public init(savedAt: Date, records: TrackerData, settings: Settings) {
        self.format = Self.currentFormat
        self.savedAt = savedAt
        self.records = records
        self.settings = settings
    }

    public init(fileContents: Data) throws {
        let decoder = JSONDecoder()
        guard let format = try? decoder.decode(Header.self, from: fileContents).format, format > 0 else {
            throw BackupError.unreadable
        }
        guard format <= Self.currentFormat else { throw BackupError.newerFormat }
        guard let backup = try? decoder.decode(Backup.self, from: fileContents), backup.isUsable else {
            throw BackupError.unreadable
        }
        self = backup
    }

    public func fileContents() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    private var isUsable: Bool {
        let day: TimeInterval = 24 * 3600
        let dates = Date(timeIntervalSinceReferenceDate: 0)..<Date(timeIntervalSinceReferenceDate: 36_525 * day)
        let timer = settings.timer
        return Set(records.tasks.map(\.id)).count == records.tasks.count
            && records.tasks.allSatisfy {
                (0...1_000_000).contains($0.completedFocuses)
                    && TaskItem.estimateRange.contains($0.estimatedFocuses ?? 0)
                    && ($0.focusMinutes == nil || $0.focusLength != nil)
            }
            && records.sessions.allSatisfy { (0...day).contains($0.duration) && dates.contains($0.endedAt) }
            && [timer.focusDuration, timer.shortBreakDuration, timer.longBreakDuration].allSatisfy { $0 <= day }
            && timer.focusesPerLongBreak <= 12
            && dates.contains(savedAt)
    }
}
