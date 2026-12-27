import Foundation

public struct TaskTag: Equatable, Sendable {
    public let name: String

    public var key: String { name.lowercased() }

    public init?(in title: String) {
        guard
            title.contains("#"),
            let match = title.firstMatch(of: #/(?:^|\s)#(?<name>[\p{N}_\-]*\p{L}[\p{L}\p{M}\p{N}_\-]*)/#)
        else { return nil }
        name = String(match.name)
    }

    public static func isUsed(in tasks: [TaskItem]) -> Bool {
        tasks.contains { TaskTag(in: $0.title) != nil }
    }
}
