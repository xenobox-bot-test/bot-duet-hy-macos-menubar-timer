import Foundation

public enum SessionDayText {
    public static func text(
        of sessions: [SessionRecord],
        tasks: [TaskItem],
        date: String,
        locale: Locale,
        timeZone: TimeZone = .autoupdatingCurrent,
        in strings: Strings = .main
    ) -> String? {
        let focuses = sessions.filter { $0.phase == .focus }
        guard !focuses.isEmpty else { return nil }
        let titles = Dictionary(tasks.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        let total = DailyStatistics.summary(
            count: focuses.count,
            time: focuses.reduce(0) { $0 + $1.duration },
            in: strings
        )
        let lines = focuses.flatMap { session -> [String] in
            let zone = session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? timeZone
            let style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: zone)
            let name = session.taskID.map { titles[$0] ?? strings("Deleted task") } ?? strings("No task")
            let details = [
                DailyStatistics.length(of: session.duration, in: strings),
                session.interruptions.map { strings("Interrupted: \($0)") }
            ].compactMap { $0 }
            let time = "\(session.startedAt.formatted(style))–\(session.endedAt.formatted(style))"
            return ["- \(time) \(name) (\(details.joined(separator: ", ")))"] + (session.note.map { ["  - \($0)"] } ?? [])
        }
        return (["\(date): \(total)"] + lines).joined(separator: "\n")
    }
}
