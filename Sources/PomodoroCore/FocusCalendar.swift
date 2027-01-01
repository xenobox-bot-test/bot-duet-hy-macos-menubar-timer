import Foundation

public enum FocusCalendar {
    public static let weeks = 12
    private static let margin: TimeInterval = 2 * 24 * 3600

    public static func pageCount(
        for sessions: [SessionRecord],
        endingAt now: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Int {
        guard
            let oldest = StatisticsPages.oldestDay(in: sessions, calendar: calendar),
            let firstWeek = calendar.dateInterval(of: .weekOfYear, for: oldest)?.start,
            let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start
        else { return 1 }
        let days = calendar.dateComponents([.day], from: firstWeek, to: thisWeek).day ?? 0
        return max(0, days) / 7 / weeks + 1
    }

    public static func statistics(
        onPage page: Int = 0,
        endingAt now: Date,
        sessions: [SessionRecord],
        calendar: Calendar = .autoupdatingCurrent
    ) -> [[DailyStatistics]] {
        let today = calendar.startOfDay(for: now)
        guard
            let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start,
            let first = calendar.date(byAdding: .day, value: -7 * (weeks * (page + 1) - 1), to: thisWeek)
        else { return [] }
        let totals = totals(of: sessions, since: first, calendar: calendar)
        return (0..<weeks).map { week in
            (0..<7).compactMap { day in
                calendar.date(byAdding: .day, value: week * 7 + day, to: first).map(calendar.startOfDay)
            }
            .filter { $0 <= today }
            .map { DailyStatistics(day: $0, focusCount: totals[$0]?.count ?? 0, focusTime: totals[$0]?.time ?? 0) }
        }
    }

    private static func totals(
        of sessions: [SessionRecord],
        since first: Date,
        calendar: Calendar
    ) -> [Date: (count: Int, time: TimeInterval)] {
        var finder = DayFinder(calendar: calendar)
        var result: [Date: (count: Int, time: TimeInterval)] = [:]
        for session in sessions.reversed() {
            if session.endedAt < first.addingTimeInterval(-margin) { break }
            guard session.phase == .focus, let day = finder.day(of: session) else { continue }
            let total = result[day] ?? (0, 0)
            result[day] = (total.count + 1, total.time + session.duration)
        }
        return result
    }
}
