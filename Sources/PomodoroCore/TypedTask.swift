import Foundation

public struct TypedTask: Equatable, Sendable {
    private static let dayNames: [[String]] = [
        ["sun", "sunday", "일", "일요일"],
        ["mon", "monday", "월", "월요일"],
        ["tue", "tuesday", "화", "화요일"],
        ["wed", "wednesday", "수", "수요일"],
        ["thu", "thursday", "목", "목요일"],
        ["fri", "friday", "금", "금요일"],
        ["sat", "saturday", "토", "토요일"]
    ]

    public private(set) var title: String
    public private(set) var estimate: Int?
    public private(set) var dueDay: DueDay?
    public private(set) var focusMinutes: Int?

    public init?(_ text: String, today: DueDay = DueDay(Date())) {
        title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        while takeEstimate() || takeFocusMinutes() || takeDueDay(today: today) {}
    }

    var item: TaskItem { TaskItem(title: title, estimatedFocuses: estimate, dueDay: dueDay, focusMinutes: focusMinutes) }

    private mutating func takeEstimate() -> Bool {
        guard
            estimate == nil,
            let match = title.wholeMatch(of: #/(?<rest>.*\S)\s+/\s?(?<number>[0-9]{1,2})/#.dotMatchesNewlines()),
            let count = Int(match.number), count > 0, TaskItem.estimateRange.contains(count)
        else { return false }
        estimate = count
        title = String(match.rest)
        return true
    }

    private mutating func takeFocusMinutes() -> Bool {
        guard
            focusMinutes == nil,
            let match = title.wholeMatch(
                of: #/(?<rest>.*\S)\s+/\s?(?<number>[0-9]{1,3})\s?(?:min|m|분)/#.dotMatchesNewlines().ignoresCase()
            ),
            let minutes = Int(match.number), SessionEntry.minutesRange.contains(minutes)
        else { return false }
        focusMinutes = minutes
        title = String(match.rest)
        return true
    }

    private mutating func takeDueDay(today: DueDay) -> Bool {
        guard
            dueDay == nil,
            let match = title.wholeMatch(of: #/(?<rest>.*\S)\s+@(?<name>\S+)/#.dotMatchesNewlines()),
            let day = Self.day(named: match.name.lowercased(), from: today)
        else { return false }
        dueDay = day
        title = String(match.rest)
        return true
    }

    private static func day(named name: String, from today: DueDay) -> DueDay? {
        switch name {
        case "today", "오늘": return today
        case "tomorrow", "내일": return today.adding(days: 1)
        case "모레": return today.adding(days: 2)
        default:
            if let date = date(named: name, from: today) { return date }
            guard let weekday = dayNames.firstIndex(where: { $0.contains(name) }) else { return nil }
            return (1...7).map(today.adding).first { $0.weekday == weekday + 1 }
        }
    }

    private static func date(named name: String, from today: DueDay) -> DueDay? {
        if let match = name.wholeMatch(of: #/(?<month>[0-9]{1,2})(?:/|월)(?<day>[0-9]{1,2})일?/#) {
            guard let month = Int(match.month), let day = Int(match.day) else { return nil }
            return today.next(month: month, day: day)
        }
        if let match = name.wholeMatch(of: #/(?<day>[0-9]{1,2})일/#) {
            return Int(match.day).flatMap { today.next(day: $0) }
        }
        return nil
    }
}
