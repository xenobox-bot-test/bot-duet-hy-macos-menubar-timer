import Foundation

struct SessionDays {
    private static let units: Set<Calendar.Component> = [.era, .year, .month, .day]

    private let calendar: Calendar
    private let days: Set<DateComponents>
    private let nearby: Range<Date>

    init(_ count: Int, endingAt day: Date, calendar: Calendar) {
        self.calendar = calendar
        let dates = (0..<max(0, count)).compactMap { calendar.date(byAdding: .day, value: -$0, to: day) }
        days = Set(dates.map { calendar.dateComponents(Self.units, from: $0) })
        let margin: TimeInterval = 3 * 24 * 3600
        nearby = (dates.last ?? day).addingTimeInterval(-margin)..<day.addingTimeInterval(margin)
    }

    func contains(_ session: SessionRecord) -> Bool {
        guard nearby.contains(session.endedAt) else { return false }
        return days.contains(Self.localDay(of: session, in: calendar))
    }

    static func day(of session: SessionRecord, in calendar: Calendar) -> Date? {
        calendar.date(from: localDay(of: session, in: calendar))
    }

    private static func localDay(of session: SessionRecord, in calendar: Calendar) -> DateComponents {
        var local = calendar
        if let zone = session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) {
            local.timeZone = zone
        }
        return local.dateComponents(units, from: session.endedAt)
    }
}

struct DayFinder {
    private let calendar: Calendar
    private var last: (zone: String?, times: DateInterval, day: Date)?

    init(calendar: Calendar) {
        self.calendar = calendar
    }

    mutating func day(of session: SessionRecord) -> Date? {
        if let last,
           last.zone == session.timeZoneIdentifier,
           last.times.start <= session.endedAt,
           session.endedAt < last.times.end {
            return last.day
        }
        var local = calendar
        if let zone = session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) { local.timeZone = zone }
        guard
            let times = local.dateInterval(of: .day, for: session.endedAt),
            let day = SessionDays.day(of: session, in: calendar).map(calendar.startOfDay)
        else { return nil }
        last = (session.timeZoneIdentifier, times, day)
        return day
    }
}
