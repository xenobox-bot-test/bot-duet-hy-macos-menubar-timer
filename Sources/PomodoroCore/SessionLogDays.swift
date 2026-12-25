import Foundation

public enum SessionLogDays {
    private static let margin: TimeInterval = 2 * 24 * 3600

    public static func previous(
        before day: Date?,
        in sessions: [SessionRecord],
        calendar: Calendar = .autoupdatingCurrent
    ) -> Date? {
        var finder = DayFinder(calendar: calendar)
        var found: Date?
        for session in sessions.reversed() {
            if let day, session.endedAt >= day.addingTimeInterval(margin) { continue }
            if let found, session.endedAt < found.addingTimeInterval(-margin) { break }
            guard let start = finder.day(of: session), start < day ?? .distantFuture else { continue }
            found = max(start, found ?? start)
        }
        return found
    }

    public static func next(
        after day: Date,
        in sessions: [SessionRecord],
        calendar: Calendar = .autoupdatingCurrent
    ) -> Date? {
        var finder = DayFinder(calendar: calendar)
        var found: Date?
        for session in sessions.reversed() {
            if session.endedAt < day.addingTimeInterval(-margin) { break }
            if let found, session.endedAt >= found.addingTimeInterval(margin) { continue }
            guard let start = finder.day(of: session), start > day else { continue }
            found = min(start, found ?? start)
        }
        return found
    }

    public static func indices(
        on day: Date,
        in sessions: [SessionRecord],
        calendar: Calendar = .autoupdatingCurrent
    ) -> [Int] {
        var finder = DayFinder(calendar: calendar)
        let nearby = day.addingTimeInterval(-margin)..<day.addingTimeInterval(margin)
        return sessions.indices.filter { nearby.contains(sessions[$0].endedAt) && finder.day(of: sessions[$0]) == day }
    }
}
