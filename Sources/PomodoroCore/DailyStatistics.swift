import Foundation

public struct DailyStatistics: Equatable, Sendable {
    public let day: Date
    public let focusCount: Int
    public let focusTime: TimeInterval

    public init(sessions: [SessionRecord], day: Date, calendar: Calendar = .autoupdatingCurrent) {
        let days = SessionDays(1, endingAt: day, calendar: calendar)
        let focuses = sessions.filter { $0.phase == .focus && days.contains($0) }
        self.day = calendar.startOfDay(for: day)
        self.focusCount = focuses.count
        self.focusTime = focuses.reduce(0) { $0 + $1.duration }
    }

    init(day: Date, focusCount: Int, focusTime: TimeInterval) {
        self.day = day
        self.focusCount = focusCount
        self.focusTime = focusTime
    }

    public func reachesGoal(of target: Int) -> Bool {
        GoalProgress(completed: focusCount, target: target)?.isReached ?? false
    }

    public func summary(in strings: Strings = .main) -> String {
        Self.summary(count: focusCount, time: focusTime, in: strings)
    }

    public static func summary(of days: [DailyStatistics], in strings: Strings = .main) -> String {
        summary(
            count: days.reduce(0) { $0 + $1.focusCount },
            time: days.reduce(0) { $0 + $1.focusTime },
            in: strings
        )
    }

    public static func comparison(
        of days: [DailyStatistics],
        with earlierDays: [DailyStatistics],
        in strings: Strings = .main
    ) -> String? {
        let minutes = totalMinutes(of: days)
        let earlierMinutes = totalMinutes(of: earlierDays)
        guard minutes > 0, earlierMinutes > 0 else { return nil }
        let change = minutes - earlierMinutes
        if change == 0 { return strings("Same as the 7 days before") }
        let difference = length(of: TimeInterval(abs(change) * 60), in: strings)
        return change > 0
            ? strings("\(difference) more than the 7 days before")
            : strings("\(difference) less than the 7 days before")
    }

    private static func totalMinutes(of days: [DailyStatistics]) -> Int {
        Int(days.reduce(0) { $0 + $1.focusTime } / 60)
    }

    static func summary(count: Int, time: TimeInterval, in strings: Strings) -> String {
        let length = Self.length(of: time, in: strings)
        return count == 1
            ? strings("\(count) session, \(length)")
            : strings("\(count) sessions, \(length)")
    }

    public static func length(of time: TimeInterval, in strings: Strings) -> String {
        let total = Int(time / 60)
        let (hours, minutes) = total.quotientAndRemainder(dividingBy: 60)
        if hours == 0 { return strings("\(minutes) min") }
        return minutes == 0 ? strings("\(hours) h") : strings("\(hours) h \(minutes) min")
    }

    public static func recentDays(
        _ count: Int,
        endingAt day: Date,
        sessions: [SessionRecord],
        calendar: Calendar = .autoupdatingCurrent
    ) -> [DailyStatistics] {
        let today = calendar.startOfDay(for: day)
        return (0..<max(0, count)).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: today).map {
                DailyStatistics(sessions: sessions, day: $0, calendar: calendar)
            }
        }
    }
}
