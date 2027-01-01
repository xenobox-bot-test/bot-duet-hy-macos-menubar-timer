import Foundation

public struct TaskEffort: Equatable, Sendable {
    public let today: TimeInterval
    public let total: TimeInterval

    public init?(of id: UUID, in sessions: [SessionRecord], now: Date, calendar: Calendar = .autoupdatingCurrent) {
        let days = SessionDays(1, endingAt: now, calendar: calendar)
        var today: TimeInterval = 0
        var total: TimeInterval = 0
        for session in sessions where session.taskID == id && session.phase == .focus {
            total += session.duration
            if days.contains(session) { today += session.duration }
        }
        guard total >= 60 else { return nil }
        self.today = today
        self.total = total
    }

    public func text(in strings: Strings = .main) -> String {
        let all = DailyStatistics.length(of: total, in: strings)
        guard today >= 60 else { return strings("This task: \(all) of focus in total") }
        let today = DailyStatistics.length(of: today, in: strings)
        return self.today == total
            ? strings("This task: \(today) of focus today")
            : strings("This task: \(today) today, \(all) in total")
    }

    public func finishText(in strings: Strings = .main) -> String {
        let all = DailyStatistics.length(of: total, in: strings)
        return strings("It took \(all) of focus")
    }
}
