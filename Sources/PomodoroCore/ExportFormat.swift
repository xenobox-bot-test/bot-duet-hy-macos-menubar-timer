import Foundation

public enum ExportFormat: CaseIterable, Sendable {
    case csv
    case calendar

    public var fileExtension: String {
        switch self {
        case .csv: return "csv"
        case .calendar: return "ics"
        }
    }

    public func name(in strings: Strings = .main) -> String {
        switch self {
        case .csv: return strings("Spreadsheet (CSV)")
        case .calendar: return strings("Calendar (ICS)")
        }
    }

    public func fileContents(from data: TrackerData, in strings: Strings = .main) -> Data {
        switch self {
        case .csv: return SessionCSV.fileContents(from: data)
        case .calendar: return Data(SessionCalendar.text(from: data, in: strings).utf8)
        }
    }
}
