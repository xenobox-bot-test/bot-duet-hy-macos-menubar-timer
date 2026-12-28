import Foundation

public enum TaskRepetition: Hashable, Sendable {
    case everyDay
    case weekdays
    case weekly(on: Int)

    public static func weekdayChoices(calendar: Calendar = .autoupdatingCurrent) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    public static func name(ofWeekday weekday: Int, locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar.weekdaySymbols[weekday - 1]
    }

    func lastStart(before now: Date, calendar: Calendar) -> Date? {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .everyDay:
            return today
        case .weekdays:
            return calendar.isDateInWeekend(now) ? nil : today
        case .weekly(let weekday):
            let daysAgo = (calendar.component(.weekday, from: today) - weekday + 7) % 7
            return calendar.date(byAdding: .day, value: -daysAgo, to: today)
        }
    }
}

public struct TaskItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var isDone: Bool
    public var completedFocuses: Int
    public var estimatedFocuses: Int?
    public var doneAt: Date?
    public private(set) var repeatsDaily: Bool?
    public private(set) var skipsWeekends: Bool?
    public private(set) var repeatsOnWeekday: Int?
    public var dueDay: DueDay?
    public var focusMinutes: Int?
    public internal(set) var note: String?

    public static let estimateRange = 0...24
    static let commonFocusMinutes = [10, 15, 20, 25, 30, 40, 45, 50, 60, 90]

    public init(
        id: UUID = UUID(),
        title: String,
        isDone: Bool = false,
        completedFocuses: Int = 0,
        estimatedFocuses: Int? = nil,
        doneAt: Date? = nil,
        repetition: TaskRepetition? = nil,
        dueDay: DueDay? = nil,
        focusMinutes: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.isDone = isDone
        self.completedFocuses = completedFocuses
        self.estimatedFocuses = estimatedFocuses
        self.doneAt = doneAt
        self.dueDay = dueDay
        self.focusMinutes = focusMinutes
        self.repetition = repetition
    }

    public var repetition: TaskRepetition? {
        get {
            guard repeatsDaily == true else { return nil }
            if let repeatsOnWeekday, (1...7).contains(repeatsOnWeekday) { return .weekly(on: repeatsOnWeekday) }
            return skipsWeekends == true ? .weekdays : .everyDay
        }
        set {
            repeatsDaily = newValue == nil ? nil : true
            skipsWeekends = newValue == .weekdays ? true : nil
            repeatsOnWeekday = nil
            if case .weekly(let weekday)? = newValue { repeatsOnWeekday = weekday }
        }
    }

    public var isDaily: Bool { repetition != nil }

    public var focusLength: TimeInterval? {
        guard let focusMinutes, SessionEntry.minutesRange.contains(focusMinutes) else { return nil }
        return TimeInterval(focusMinutes * 60)
    }

    public var focusMinuteChoices: [Int] {
        Set(Self.commonFocusMinutes + (focusMinutes.map { [$0] } ?? [])).sorted()
    }

    public var isPastEstimate: Bool {
        estimatedFocuses.map { completedFocuses > $0 } ?? false
    }

    public var progressText: String {
        estimatedFocuses.map { "\(completedFocuses)/\($0)" } ?? "\(completedFocuses)"
    }
}

public struct SessionRecord: Codable, Hashable, Sendable {
    public let phase: SessionPhase
    public let duration: TimeInterval
    public let endedAt: Date
    public let taskID: UUID?
    public let timeZoneIdentifier: String?
    public let note: String?
    public let interruptions: Int?

    public init(
        phase: SessionPhase,
        duration: TimeInterval,
        endedAt: Date,
        taskID: UUID? = nil,
        timeZoneIdentifier: String? = nil,
        note: String? = nil,
        interruptions: Int? = nil
    ) {
        self.phase = phase
        self.duration = duration
        self.endedAt = endedAt
        self.taskID = taskID
        self.timeZoneIdentifier = timeZoneIdentifier
        self.note = note
        self.interruptions = interruptions
    }

    public var startedAt: Date { endedAt.addingTimeInterval(-duration) }

    public static func interruptions(in sessions: [SessionRecord]) -> Int {
        sessions.reduce(0) { $0 + ($1.interruptions ?? 0) }
    }
}

public struct RemovedSession: Equatable, Sendable {
    public let session: SessionRecord
    let index: Int
}

public struct RemovedTask: Equatable, Sendable {
    public internal(set) var task: TaskItem
    let index: Int
    let wasActive: Bool
    let wasInFocus: Bool
}

public struct TrackerData: Codable, Equatable, Sendable {
    public var tasks: [TaskItem]
    public var activeTaskID: UUID?
    public var focusTaskID: UUID?
    public var sessions: [SessionRecord]
    public var interruptions: Int?

    public init(tasks: [TaskItem] = [], activeTaskID: UUID? = nil, sessions: [SessionRecord] = []) {
        self.tasks = tasks
        self.activeTaskID = activeTaskID
        self.sessions = sessions
    }
}
