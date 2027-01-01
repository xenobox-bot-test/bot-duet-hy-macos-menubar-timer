import Foundation

public struct TaskTag: Equatable, Sendable {
    public let name: String

    public var key: String { name.lowercased() }

    public init?(in title: String) {
        guard let found = Self.firstName(in: title) else { return nil }
        name = String(found)
    }

    public func range(in title: String) -> Range<String.Index>? {
        guard let found = Self.firstName(in: title), found == name else { return nil }
        return title.index(before: found.startIndex)..<found.endIndex
    }

    private static func firstName(in title: String) -> Substring? {
        guard title.contains("#") else { return nil }
        return title.firstMatch(of: #/(?:^|\s)#(?<name>[\p{N}_\-]*\p{L}[\p{L}\p{M}\p{N}_\-]*)/#)?.name
    }

    public struct Group: Equatable, Identifiable, Sendable {
        public let tag: TaskTag
        public internal(set) var tasks: [TaskItem]

        public var id: String { tag.key }
    }

    public static func groups(of tasks: [TaskItem]) -> [Group] {
        var groups: [String: Group] = [:]
        for task in tasks {
            guard let tag = TaskTag(in: task.title) else { continue }
            groups[tag.key, default: Group(tag: tag, tasks: [])].tasks.append(task)
        }
        return groups.values.sorted { ($1.tasks.count, $0.id) < ($0.tasks.count, $1.id) }
    }

    public static func isUsed(in tasks: [TaskItem]) -> Bool {
        tasks.contains { TaskTag(in: $0.title) != nil }
    }
}
