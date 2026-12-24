public struct SessionAlert: Equatable, Sendable {
    public let title: String
    public let body: String

    public init(completed: SessionPhase, next: SessionPhase, taskTitle: String? = nil, strings: Strings = .main) {
        switch completed {
        case .focus:
            title = strings("Focus session done")
        case .shortBreak, .longBreak:
            title = strings("Break is over")
        }
        switch next {
        case .focus:
            body = taskTitle.map { strings("Ready to focus on \($0)?") } ?? strings("Ready to focus?")
        case .shortBreak:
            body = strings("Time for a short break.")
        case .longBreak:
            body = strings("Time for a long break.")
        }
    }
}
