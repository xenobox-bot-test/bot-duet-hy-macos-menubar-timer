import Foundation

public struct DueDay: Codable, Hashable, Sendable {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private static let choiceOffsets = Array(0...7) + [14, 21, 28]

    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(_ date: Date, timeZone: TimeZone = .autoupdatingCurrent) {
        var local = Self.calendar
        local.timeZone = timeZone
        self.init(
            year: local.component(.year, from: date),
            month: local.component(.month, from: date),
            day: local.component(.day, from: date)
        )
    }

    private var date: Date {
        Self.calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }

    var weekday: Int { Self.calendar.component(.weekday, from: date) }

    public func adding(days: Int) -> DueDay {
        DueDay(date.addingTimeInterval(TimeInterval(days) * 86_400), timeZone: .gmt)
    }

    func next(month: Int, day: Int) -> DueDay? {
        [year, year + 1].map { DueDay(year: $0, month: month, day: day) }.first { $0.isReal && !$0.isBefore(self) }
    }

    func next(day: Int) -> DueDay? {
        (0...2)
            .map { DueDay(year: year + (month - 1 + $0) / 12, month: (month - 1 + $0) % 12 + 1, day: day) }
            .first { $0.isReal && !$0.isBefore(self) }
    }

    private var isReal: Bool { DueDay(date, timeZone: .gmt) == self }

    public func isBefore(_ other: DueDay) -> Bool { date < other.date }

    public static func choices(from today: DueDay, keeping chosen: DueDay?) -> [DueDay] {
        let days = choiceOffsets.map(today.adding)
        guard let chosen, !days.contains(chosen) else { return days }
        return (days + [chosen]).sorted { $0.isBefore($1) }
    }

    public func shortText(today: DueDay, locale: Locale, in strings: Strings = .main) -> String {
        if isBefore(today) { return strings("Overdue") }
        if self == today { return strings("Today") }
        if self == today.adding(days: 1) { return strings("Tomorrow") }
        return date.formatted(style(locale).month(.abbreviated).day())
    }

    public func menuText(today: DueDay, locale: Locale, in strings: Strings = .main) -> String {
        if self == today || self == today.adding(days: 1) {
            return shortText(today: today, locale: locale, in: strings)
        }
        return date.formatted(style(locale).weekday(.abbreviated).month(.abbreviated).day())
    }

    public func fullText(today: DueDay, locale: Locale, in strings: Strings = .main) -> String {
        let text = menuText(today: today, locale: locale, in: strings)
        if isBefore(today) { return strings("Was due \(text)") }
        if self == today { return strings("Due today") }
        if self == today.adding(days: 1) { return strings("Due tomorrow") }
        return strings("Due \(text)")
    }

    private func style(_ locale: Locale) -> Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: Self.calendar, timeZone: .gmt)
    }
}
