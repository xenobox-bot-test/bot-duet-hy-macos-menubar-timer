import Foundation

public struct TaskFocus: Equatable, Identifiable, Sendable {
    public enum ID: Hashable, Sendable {
        case task(UUID)
        case noTask
        case deletedTasks
        case tag(String)
        case noTag
    }

    public let id: ID
    public let title: String?
    public let focusCount: Int
    public let focusTime: TimeInterval
    public internal(set) var notes: [String] = []

    public func name(in strings: Strings = .main) -> String {
        switch id {
        case .task: return title ?? strings("Deleted task")
        case .noTask: return strings("No task")
        case .deletedTasks: return strings("Deleted tasks")
        case .tag(let key): return "#\(title ?? key)"
        case .noTag: return strings("No tag")
        }
    }

    public func summary(in strings: Strings = .main) -> String {
        DailyStatistics.summary(count: focusCount, time: focusTime, in: strings)
    }

    public static func percentages(of items: [TaskFocus]) -> [Int] {
        let total = items.reduce(0) { $0 + $1.focusTime }
        guard total > 0 else { return items.map { _ in 0 } }
        let exact = items.map { $0.focusTime / total * 100 }
        var percentages = exact.map { Int($0) }
        let missing = 100 - percentages.reduce(0, +)
        let order = exact.indices.sorted {
            (exact[$1] - Double(percentages[$1]), $0) < (exact[$0] - Double(percentages[$0]), $1)
        }
        for index in order.prefix(max(0, missing)) { percentages[index] += 1 }
        return percentages
    }

    public static func text(of items: [TaskFocus], dates: String, in strings: Strings = .main) -> String {
        let total = DailyStatistics.summary(
            count: items.reduce(0) { $0 + $1.focusCount },
            time: items.reduce(0) { $0 + $1.focusTime },
            in: strings
        )
        let lines = items.flatMap { item in
            ["- \(item.name(in: strings)): \(item.summary(in: strings))"] + item.notes.map { "  - \($0)" }
        }
        return (["\(dates): \(total)"] + lines).joined(separator: "\n")
    }

    private static func notes(of sessions: [SessionRecord]) -> [String] {
        var seen: Set<String> = []
        return sessions.compactMap(\.note).filter { seen.insert($0).inserted }
    }

    public static func breakdown(
        of data: TrackerData,
        days count: Int,
        endingAt day: Date,
        byTag: Bool = false,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [TaskFocus] {
        let days = SessionDays(count, endingAt: day, calendar: calendar)
        let titles = Dictionary(data.tasks.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        let tags = byTag ? titles.compactMapValues(TaskTag.init(in:)) : [:]
        let tagNames = Dictionary(
            data.tasks.compactMap { tags[$0.id] }.map { ($0.key, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )
        let groups = Dictionary(grouping: data.sessions.filter { $0.phase == .focus && days.contains($0) }) {
            session -> ID in
            if byTag { return session.taskID.flatMap { tags[$0] }.map { ID.tag($0.key) } ?? .noTag }
            guard let taskID = session.taskID else { return .noTask }
            return titles[taskID] == nil ? .deletedTasks : .task(taskID)
        }
        let order = byTag
            ? tagNames.keys.sorted().map(ID.tag) + [.noTag]
            : data.tasks.map { ID.task($0.id) } + [.noTask, .deletedTasks]
        return order.compactMap { id -> TaskFocus? in
            guard let sessions = groups[id] else { return nil }
            var title: String?
            if case .task(let taskID) = id { title = titles[taskID] }
            if case .tag(let key) = id { title = tagNames[key] }
            return TaskFocus(
                id: id,
                title: title,
                focusCount: sessions.count,
                focusTime: sessions.reduce(0) { $0 + $1.duration },
                notes: notes(of: sessions)
            )
        }
        .enumerated()
        .sorted { ($1.element.focusTime, $0.offset) < ($0.element.focusTime, $1.offset) }
        .map(\.element)
    }
}
