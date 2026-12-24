import Foundation

public struct DailyStatistics: Equatable, Sendable {
    public let day: Date
    public let focusCount: Int
    public let focusTime: TimeInterval

    public init(sessions: [SessionRecord], day: Date, calendar: Calendar = .current) {
        let focuses = sessions.filter {
            $0.phase == .focus && calendar.isDate($0.endedAt, inSameDayAs: day)
        }
        self.day = calendar.startOfDay(for: day)
        self.focusCount = focuses.count
        self.focusTime = focuses.reduce(0) { $0 + $1.duration }
    }

    public var summary: String {
        "\(focusCount) \(focusCount == 1 ? "session" : "sessions"), \(Int(focusTime / 60)) min"
    }

    public static func recentDays(
        _ count: Int,
        endingAt day: Date,
        sessions: [SessionRecord],
        calendar: Calendar = .current
    ) -> [DailyStatistics] {
        let today = calendar.startOfDay(for: day)
        return (0..<max(0, count)).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: today).map {
                DailyStatistics(sessions: sessions, day: $0, calendar: calendar)
            }
        }
    }
}
