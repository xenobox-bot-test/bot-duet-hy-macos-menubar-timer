public struct SessionAlert: Equatable, Sendable {
    public let title: String
    public let body: String
    public let startOffer: StartOffer?
    public let offersMoreTime: Bool

    public init(focusEndingSoonOn taskTitle: String?, offersMoreTime: Bool = false, strings: Strings = .main) {
        title = strings("1 minute of focus left")
        body = taskTitle.map { strings("Time to wrap up: \($0)") } ?? strings("Time to wrap up.")
        startOffer = nil
        self.offersMoreTime = offersMoreTime
    }

    public init(
        completed: SessionPhase,
        next: SessionPhase,
        taskTitle: String? = nil,
        nextHasStarted: Bool = false,
        startOffer: StartOffer? = nil,
        strings: Strings = .main
    ) {
        self.startOffer = startOffer
        offersMoreTime = false
        switch completed {
        case .focus:
            title = strings("Focus session done")
        case .shortBreak, .longBreak:
            title = strings("Break is over")
        }
        switch next {
        case .focus where nextHasStarted:
            body = taskTitle.map { strings("Focus has started: \($0)") } ?? strings("Focus has started.")
        case .focus:
            body = taskTitle.map { strings("Ready to focus on \($0)?") } ?? strings("Ready to focus?")
        case .shortBreak:
            body = strings("Time for a short break.")
        case .longBreak:
            body = strings("Time for a long break.")
        }
    }
}
