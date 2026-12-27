import Foundation

public enum SessionCSV {
    public static func text(from data: TrackerData, currentTimeZone: TimeZone = .autoupdatingCurrent) -> String {
        let titles = Dictionary(data.tasks.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        let header = ["Ended at", "Time zone", "Type", "Minutes", "Task", "Note", "Interruptions"]
        var formatters: [TimeZone: ISO8601DateFormatter] = [:]
        let rows = data.sessions.map { session in
            let zone = session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? currentTimeZone
            let formatter = formatters[zone] ?? timestampFormatter(in: zone)
            formatters[zone] = formatter
            return [
                formatter.string(from: session.endedAt),
                zone.identifier,
                name(of: session.phase),
                String(format: "%g", session.duration / 60),
                session.taskID.map { titles[$0] ?? "Deleted task" } ?? "",
                session.note ?? "",
                session.interruptions.map(String.init) ?? ""
            ]
        }
        return ([header] + rows)
            .map { $0.map(escaped).joined(separator: ",") + "\r\n" }
            .joined()
    }

    public static func fileContents(from data: TrackerData) -> Data {
        Data([0xEF, 0xBB, 0xBF]) + Data(text(from: data).utf8)
    }

    private static func escaped(_ field: String) -> String {
        guard field.unicodeScalars.contains(where: { ",\"\r\n".unicodeScalars.contains($0) }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func timestampFormatter(in zone: TimeZone) -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = zone
        return formatter
    }

    private static func name(of phase: SessionPhase) -> String {
        switch phase {
        case .focus: return "Focus"
        case .shortBreak: return "Short break"
        case .longBreak: return "Long break"
        }
    }
}
