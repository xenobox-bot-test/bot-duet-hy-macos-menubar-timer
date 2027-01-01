import Foundation

public enum SessionCalendar {
    private static let longestLine = 75

    public static func text(from data: TrackerData, in strings: Strings = .main) -> String {
        let titles = Dictionary(data.tasks.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withYear, .withMonth, .withDay, .withTime, .withTimeZone]
        let events = data.sessions.filter { $0.phase == .focus }.flatMap { session -> [String] in
            let title = session.taskID.map { titles[$0] ?? strings("Deleted task") } ?? strings("Focus")
            let event = [
                "BEGIN:VEVENT",
                "UID:focus-\(Int(session.startedAt.timeIntervalSince1970))@pomodorobar",
                "DTSTAMP:" + formatter.string(from: session.endedAt),
                "DTSTART:" + formatter.string(from: session.startedAt),
                "DTEND:" + formatter.string(from: session.endedAt),
                "SUMMARY:" + escaped(title)
            ]
            let note = session.note.map { ["DESCRIPTION:" + escaped($0)] } ?? []
            return event + note + ["TRANSP:TRANSPARENT", "END:VEVENT"]
        }
        let lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//PomodoroBar//Focus sessions//EN"] + events + ["END:VCALENDAR"]
        return lines.map { folded($0) + "\r\n" }.joined()
    }

    private static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
            .components(separatedBy: .newlines).filter { !$0.isEmpty }.joined(separator: "\\n")
    }

    private static func folded(_ line: String) -> String {
        guard line.utf8.count > longestLine else { return line }
        var result = ""
        var length = 0
        for character in line {
            let size = String(character).utf8.count
            if length + size > longestLine {
                result += "\r\n "
                length = 1
            }
            result.append(character)
            length += size
        }
        return result
    }
}
