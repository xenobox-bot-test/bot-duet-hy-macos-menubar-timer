import Foundation

public struct TaskSessions: Equatable, Sendable {
    public let focus: TaskFocus
    public let indices: [Int]

    public init(of id: TaskFocus.ID, in data: TrackerData) {
        let known = id == .deletedTasks ? Set(data.tasks.map(\.id)) : []
        var tags: [UUID: TaskTag] = [:]
        switch id {
        case .tag, .noTag:
            for task in data.tasks { tags[task.id] = TaskTag(in: task.title) }
        default:
            break
        }
        indices = data.sessions.indices.filter { index in
            let session = data.sessions[index]
            guard session.phase == .focus else { return false }
            switch id {
            case .task(let taskID): return session.taskID == taskID
            case .noTask: return session.taskID == nil
            case .deletedTasks: return session.taskID.map { !known.contains($0) } ?? false
            case .tag(let key): return session.taskID.flatMap { tags[$0] }?.key == key
            case .noTag: return session.taskID.flatMap { tags[$0] } == nil
            }
        }
        var title: String?
        if case .task(let taskID) = id { title = data.tasks.first { $0.id == taskID }?.title }
        if case .tag(let key) = id { title = data.tasks.compactMap { tags[$0.id] }.first { $0.key == key }?.name }
        focus = TaskFocus(
            id: id,
            title: title,
            focusCount: indices.count,
            focusTime: indices.reduce(0) { $0 + data.sessions[$1].duration }
        )
    }
}
