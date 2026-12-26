import Foundation

public struct TaskSessions: Equatable, Sendable {
    public let focus: TaskFocus
    public let indices: [Int]

    public init(of id: TaskFocus.ID, in data: TrackerData) {
        let known = id == .deletedTasks ? Set(data.tasks.map(\.id)) : []
        indices = data.sessions.indices.filter { index in
            let session = data.sessions[index]
            guard session.phase == .focus else { return false }
            switch id {
            case .task(let taskID): return session.taskID == taskID
            case .noTask: return session.taskID == nil
            case .deletedTasks: return session.taskID.map { !known.contains($0) } ?? false
            }
        }
        var title: String?
        if case .task(let taskID) = id { title = data.tasks.first { $0.id == taskID }?.title }
        focus = TaskFocus(
            id: id,
            title: title,
            focusCount: indices.count,
            focusTime: indices.reduce(0) { $0 + data.sessions[$1].duration }
        )
    }
}
