import Foundation

public struct TaskChecklist: Equatable, Sendable {
    public let count: Int
    public let text: String

    public init?(
        open: [TaskItem],
        done: [TaskItem],
        today: DueDay,
        timeZone: TimeZone = .autoupdatingCurrent,
        locale: Locale,
        in strings: Strings = .main
    ) {
        let doneToday = done.filter { task in task.doneAt.map { DueDay($0, timeZone: timeZone) == today } ?? false }
        let openLines = open.map { task in
            let details = [
                task.estimatedFocuses == nil ? nil : task.progressText,
                task.dueDay?.fullText(today: today, locale: locale, in: strings)
            ].compactMap { $0 }
            return "- [ ] \(task.title)" + (details.isEmpty ? "" : " (\(details.joined(separator: ", ")))")
        }
        let lines = doneToday.map { "- [x] \($0.title)" } + openLines
        guard !lines.isEmpty else { return nil }
        count = lines.count
        text = lines.joined(separator: "\n")
    }
}
