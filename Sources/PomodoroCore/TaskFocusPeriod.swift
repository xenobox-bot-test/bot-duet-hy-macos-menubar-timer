import Foundation

public enum TaskFocusPeriod: CaseIterable, Hashable, Sendable {
    case today
    case lastDay
    case week
    case month
    case thisMonth
    case lastMonth

    public func days(endingAt end: Date, calendar: Calendar = .autoupdatingCurrent) -> Int {
        switch self {
        case .today, .lastDay: return 1
        case .week: return 7
        case .month: return 30
        case .thisMonth, .lastMonth: return calendar.component(.day, from: end)
        }
    }

    public func end(in data: TrackerData, now: Date, calendar: Calendar = .autoupdatingCurrent) -> Date {
        switch self {
        case .today, .week, .month, .thisMonth:
            return now
        case .lastDay:
            return Self.lastFocusDay(in: data, before: now, calendar: calendar)
        case .lastMonth:
            let start = calendar.dateInterval(of: .month, for: now)?.start ?? now
            return calendar.date(byAdding: .day, value: -1, to: start) ?? now
        }
    }

    public func name(
        in data: TrackerData,
        now: Date,
        locale: Locale,
        calendar: Calendar = .autoupdatingCurrent,
        strings: Strings = .main
    ) -> String {
        switch self {
        case .today: return strings("Today")
        case .week: return strings("Last 7 days")
        case .month: return strings("Last 30 days")
        case .thisMonth, .lastMonth:
            let end = self.end(in: data, now: now, calendar: calendar)
            let month = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.wide)
            return end.formatted(calendar.isDate(end, equalTo: now, toGranularity: .year) ? month : month.year())
        case .lastDay:
            let day = Self.lastFocusDay(in: data, before: now, calendar: calendar)
            let daysAgo = calendar.dateComponents([.day], from: day, to: calendar.startOfDay(for: now)).day ?? 0
            let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            if daysAgo <= 1 { return strings("Yesterday") }
            return day.formatted(daysAgo < 7 ? style.weekday(.wide) : style.month(.abbreviated).day())
        }
    }

    private static func lastFocusDay(in data: TrackerData, before now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        var finder = DayFinder(calendar: calendar)
        for session in data.sessions.reversed() where session.phase == .focus {
            if let day = finder.day(of: session), day < today { return day }
        }
        return calendar.date(byAdding: .day, value: -1, to: today) ?? today
    }
}
