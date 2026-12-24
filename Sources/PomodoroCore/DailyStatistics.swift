import Foundation

public struct DailyStatistics: Equatable, Sendable {
    public let day: Date
    public let focusCount: Int
    public let focusTime: TimeInterval

    public init(sessions: [SessionRecord], day: Date, calendar: Calendar = .autoupdatingCurrent) {
        let wanted = calendar.dateComponents([.era, .year, .month, .day], from: day)
        let focuses = sessions.filter { session in
            guard
                session.phase == .focus,
                abs(session.endedAt.timeIntervalSince(day)) < 3 * 24 * 3600
            else { return false }
            var local = calendar
            if let zone = session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) {
                local.timeZone = zone
            }
            return local.dateComponents([.era, .year, .month, .day], from: session.endedAt) == wanted
        }
        self.day = calendar.startOfDay(for: day)
        self.focusCount = focuses.count
        self.focusTime = focuses.reduce(0) { $0 + $1.duration }
    }

    public func summary(in strings: Strings = .main) -> String {
        let minutes = Int(focusTime / 60)
        return focusCount == 1
            ? strings("\(focusCount) session, \(minutes) min")
            : strings("\(focusCount) sessions, \(minutes) min")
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
