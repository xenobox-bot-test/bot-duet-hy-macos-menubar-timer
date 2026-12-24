public struct SessionAlert: Equatable, Sendable {
    public let title: String
    public let body: String

    public init(completed: SessionPhase, next: SessionPhase, taskTitle: String? = nil) {
        switch completed {
        case .focus:
            title = "Focus session done"
        case .shortBreak, .longBreak:
            title = "Break is over"
        }
        switch next {
        case .focus:
            body = taskTitle.map { "Ready to focus on \($0)?" } ?? "Ready to focus?"
        case .shortBreak:
            body = "Time for a short break."
        case .longBreak:
            body = "Time for a long break."
        }
    }
}
