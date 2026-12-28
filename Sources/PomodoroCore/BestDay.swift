import Foundation

public struct BestDay: Equatable, Sendable {
    static let fewestDays = 3

    public let day: Date
    public let focusTime: TimeInterval

    public init?(sessions: [SessionRecord], calendar: Calendar = .autoupdatingCurrent) {
        var finder = DayFinder(calendar: calendar)
        var times: [Date: TimeInterval] = [:]
        for session in sessions where session.phase == .focus {
            if let day = finder.day(of: session) { times[day, default: 0] += session.duration }
        }
        guard
            times.count >= Self.fewestDays,
            let best = times.max(by: { ($0.value, $0.key) < ($1.value, $1.key) }),
            best.value >= 60
        else { return nil }
        day = best.key
        focusTime = best.value
    }

    public func text(
        now: Date,
        locale: Locale,
        calendar: Calendar = .autoupdatingCurrent,
        in strings: Strings = .main
    ) -> String {
        let length = DailyStatistics.length(of: focusTime, in: strings)
        if calendar.isDate(day, inSameDayAs: now) { return strings("Best day: today, \(length)") }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month().day()
        let isThisYear = calendar.isDate(day, equalTo: now, toGranularity: .year)
        let name = day.formatted(isThisYear ? style : style.year())
        return strings("Best day: \(name), \(length)")
    }
}
