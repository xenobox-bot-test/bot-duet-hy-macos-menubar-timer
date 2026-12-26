import Foundation

public enum FocusStreak {
    private static let margin: TimeInterval = 2 * 24 * 3600

    public static func days(
        in sessions: [SessionRecord],
        endingAt now: Date,
        focusesPerDay: Int = 1,
        skipsWeekends: Bool = false,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Int {
        let needed = max(1, focusesPerDay)
        var counter = DayCounter(sessions: sessions, calendar: calendar)
        var day = calendar.startOfDay(for: now)
        var length = counter.focuses(on: day, margin: margin) >= needed ? 1 : 0
        while let previous = calendar.date(byAdding: .day, value: -1, to: day).map(calendar.startOfDay) {
            if counter.focuses(on: previous, margin: margin) >= needed {
                length += 1
            } else if !skipsWeekends || !calendar.isDateInWeekend(previous) {
                break
            }
            day = previous
        }
        return length
    }

    public static func longest(
        in sessions: [SessionRecord],
        focusesPerDay: Int = 1,
        skipsWeekends: Bool = false,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Int {
        var finder = DayFinder(calendar: calendar)
        var counts: [Date: Int] = [:]
        for session in sessions where session.phase == .focus {
            if let day = finder.day(of: session) { counts[day, default: 0] += 1 }
        }
        let reached = Set(counts.filter { $0.value >= max(1, focusesPerDay) }.keys)
        var longest = 0
        var length = 0
        var expected: Date?
        for day in reached.sorted() {
            while skipsWeekends, let skipped = expected, skipped < day, calendar.isDateInWeekend(skipped) {
                expected = nextDay(after: skipped, in: calendar)
            }
            length = expected == day ? length + 1 : 1
            longest = max(longest, length)
            expected = nextDay(after: day, in: calendar)
        }
        return longest
    }

    private static func nextDay(after day: Date, in calendar: Calendar) -> Date? {
        calendar.date(byAdding: .day, value: 1, to: day).map(calendar.startOfDay)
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
