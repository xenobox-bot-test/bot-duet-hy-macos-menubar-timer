import Foundation

public enum StatisticsPages {
    public static let days = 7

    public static func count(
        for sessions: [SessionRecord],
        endingAt now: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Int {
        guard let oldest = oldestDay(in: sessions, calendar: calendar) else { return 1 }
        let today = calendar.startOfDay(for: now)
        let age = calendar.dateComponents([.day], from: oldest, to: today).day ?? 0
        return max(0, age) / days + 1
    }

    static func oldestDay(in sessions: [SessionRecord], calendar: Calendar) -> Date? {
        let focuses = sessions.filter { $0.phase == .focus }
        guard let earliestEnd = focuses.map(\.endedAt).min() else { return nil }
        let candidates = focuses.filter { $0.endedAt < earliestEnd.addingTimeInterval(2 * 24 * 3600) }
        return candidates.compactMap { SessionDays.day(of: $0, in: calendar) }.min()
    }

    public static func statistics(
        onPage page: Int,
        endingAt now: Date,
        sessions: [SessionRecord],
        calendar: Calendar = .autoupdatingCurrent
    ) -> [DailyStatistics] {
        let lastDay = calendar.date(byAdding: .day, value: -page * days, to: now) ?? now
        return DailyStatistics.recentDays(days, endingAt: lastDay, sessions: sessions, calendar: calendar)
    }
}
