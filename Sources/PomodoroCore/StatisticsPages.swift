import Foundation

public enum StatisticsPages {
    public static let days = 7

    public static func count(
        for sessions: [SessionRecord],
        endingAt now: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Int {
        let focuses = sessions.filter { $0.phase == .focus }
        guard let earliestEnd = focuses.map(\.endedAt).min() else { return 1 }
        let candidates = focuses.filter { $0.endedAt < earliestEnd.addingTimeInterval(2 * 24 * 3600) }
        let today = calendar.startOfDay(for: now)
        let oldest = candidates.compactMap { SessionDays.day(of: $0, in: calendar) }.min() ?? today
        let age = calendar.dateComponents([.day], from: oldest, to: today).day ?? 0
        return max(0, age) / days + 1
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
