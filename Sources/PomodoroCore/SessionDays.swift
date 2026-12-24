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
        var local = calendar
        if let zone = session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) {
            local.timeZone = zone
        }
        return days.contains(local.dateComponents(Self.units, from: session.endedAt))
    }
}
