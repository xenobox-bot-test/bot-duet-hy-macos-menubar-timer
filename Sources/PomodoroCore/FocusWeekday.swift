import Foundation

public struct FocusWeekday: Equatable, Sendable {
    static let fewestDays = 14

    public let day: Date
    public let averageTime: TimeInterval

    public init?(weeks: [[DailyStatistics]], endsToday: Bool = true, calendar: Calendar = .autoupdatingCurrent) {
        let days = weeks.joined().dropLast(endsToday ? 1 : 0).drop { $0.focusCount == 0 }
        guard days.count >= Self.fewestDays else { return nil }
        let averages = Dictionary(grouping: days) { calendar.component(.weekday, from: $0.day) }.values.map { days in
            (day: days[0].day, time: days.reduce(0) { $0 + $1.focusTime } / Double(days.count))
        }
        guard let best = averages.max(by: { ($0.time, $1.day) < ($1.time, $0.day) }), best.time >= 60 else { return nil }
        day = best.day
        averageTime = best.time
    }

    public func text(locale: Locale, timeZone: TimeZone = .autoupdatingCurrent, in strings: Strings = .main) -> String {
        let name = day.formatted(Date.FormatStyle(locale: locale, timeZone: timeZone).weekday(.wide))
        let length = DailyStatistics.length(of: averageTime, in: strings)
        return strings("Most focus on \(name), \(length) on average")
    }
}
