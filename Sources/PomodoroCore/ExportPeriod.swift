import Foundation

public enum ExportPeriod: CaseIterable, Sendable {
    case all
    case last7Days
    case last30Days

    private var days: Int? {
        switch self {
        case .all: return nil
        case .last7Days: return 7
        case .last30Days: return 30
        }
    }

    public func name(in strings: Strings = .main) -> String {
        switch self {
        case .all: return strings("All sessions")
        case .last7Days: return strings("Last 7 days")
        case .last30Days: return strings("Last 30 days")
        }
    }

    public func records(
        from data: TrackerData,
        endingAt now: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> TrackerData {
        guard
            let days,
            let start = calendar.date(byAdding: .day, value: 1 - days, to: now)
        else { return data }
        let firstDay = calendar.startOfDay(for: start)
        var selected = data
        selected.sessions = data.sessions.filter { session in
            SessionDays.day(of: session, in: calendar).map { $0 >= firstDay } ?? true
        }
        return selected
    }
}
