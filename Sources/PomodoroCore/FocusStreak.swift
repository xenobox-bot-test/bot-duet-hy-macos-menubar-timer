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
    private let calendar: Calendar
    private var counts: [Date: Int] = [:]
    private var lastDay: (zone: String?, times: DateInterval, start: Date)?

    init(sessions: [SessionRecord], calendar: Calendar) {
        unread = sessions[...]
        self.calendar = calendar
    }

    mutating func focuses(on day: Date, margin: TimeInterval) -> Int {
        while let session = unread.last, session.endedAt >= day.addingTimeInterval(-margin) {
            unread.removeLast()
            guard session.phase == .focus, let start = start(of: session) else { continue }
            counts[start, default: 0] += 1
        }
        return counts[day] ?? 0
    }

    private mutating func start(of session: SessionRecord) -> Date? {
        if let lastDay,
           lastDay.zone == session.timeZoneIdentifier,
           lastDay.times.start <= session.endedAt,
           session.endedAt < lastDay.times.end {
            return lastDay.start
        }
        var local = calendar
        if let zone = session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) { local.timeZone = zone }
        guard
            let times = local.dateInterval(of: .day, for: session.endedAt),
            let start = SessionDays.day(of: session, in: calendar)
        else { return nil }
        lastDay = (session.timeZoneIdentifier, times, calendar.startOfDay(for: start))
        return lastDay?.start
    }
}
