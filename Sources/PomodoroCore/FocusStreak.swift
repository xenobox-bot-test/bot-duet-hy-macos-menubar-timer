import Foundation

public enum FocusStreak {
    private static let margin: TimeInterval = 2 * 24 * 3600

    public static func days(
        in sessions: [SessionRecord],
        endingAt now: Date,
        focusesPerDay: Int = 1,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Int {
        let needed = max(1, focusesPerDay)
        var counter = DayCounter(sessions: sessions, calendar: calendar)
        var day = calendar.startOfDay(for: now)
        var length = counter.focuses(on: day, margin: margin) >= needed ? 1 : 0
        while let previous = calendar.date(byAdding: .day, value: -1, to: day).map(calendar.startOfDay),
              counter.focuses(on: previous, margin: margin) >= needed {
            length += 1
            day = previous
        }
        return length
    }
}

private struct DayCounter {
    private var unread: ArraySlice<SessionRecord>
    private var finder: DayFinder
    private var counts: [Date: Int] = [:]

    init(sessions: [SessionRecord], calendar: Calendar) {
        unread = sessions[...]
        finder = DayFinder(calendar: calendar)
    }

    mutating func focuses(on day: Date, margin: TimeInterval) -> Int {
        while let session = unread.last, session.endedAt >= day.addingTimeInterval(-margin) {
            unread.removeLast()
            guard session.phase == .focus, let start = finder.day(of: session) else { continue }
            counts[start, default: 0] += 1
        }
        return counts[day] ?? 0
    }
}
