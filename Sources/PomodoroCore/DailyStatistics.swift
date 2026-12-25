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

    static func summary(count: Int, time: TimeInterval, in strings: Strings) -> String {
        let minutes = Int(time / 60)
        return count == 1
            ? strings("\(count) session, \(minutes) min")
            : strings("\(count) sessions, \(minutes) min")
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
