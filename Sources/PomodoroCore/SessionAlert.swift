public struct SessionAlert: Equatable, Sendable {
    static let mostTitles = 3

    public let title: String
    public let body: String
    public let startOffer: StartOffer?
    public let offersMoreTime: Bool
    public private(set) var offersResume = false
    public private(set) var offersPostponement = false

    public init(focusEndingSoonOn taskTitle: String?, offersMoreTime: Bool = false, strings: Strings = .main) {
        title = strings("1 minute of focus left")
        body = taskTitle.map { strings("Time to wrap up: \($0)") } ?? strings("Time to wrap up.")
        startOffer = nil
        self.offersMoreTime = offersMoreTime
    }

    public init(focusPausedFor minutes: Int, taskTitle: String?, strings: Strings = .main) {
        title = strings("Focus has been paused for \(minutes) minutes")
        body = Self.readyToFocus(on: taskTitle, in: strings)
        startOffer = nil
        offersMoreTime = false
        offersResume = true
    }

    public init(dueTasks titles: [String], strings: Strings = .main) {
        title = strings("Tasks due by today: \(titles.count)")
        let shown = titles.prefix(Self.mostTitles).joined(separator: ", ")
        body = titles.count > Self.mostTitles ? shown + ", …" : shown
        startOffer = nil
        offersMoreTime = false
    }

    public init(day: DailyStatistics, tasksDone: Int, longest: TaskFocus?, strings: Strings = .main) {
        let total = day.summary(in: strings)
        title = strings("Today: \(total)")
        let done = tasksDone == 1 ? strings("\(tasksDone) task done today") : strings("\(tasksDone) tasks done today")
        let most = longest.map { focus in
            let name = focus.name(in: strings)
            let length = DailyStatistics.length(of: focus.focusTime, in: strings)
            return strings("Most on \(name): \(length)")
        }
        body = [tasksDone > 0 ? done : nil, most].compactMap { $0 }.joined(separator: " · ")
        startOffer = nil
        offersMoreTime = false
    }

    public init(minutesSinceBreak minutes: Int, taskTitle: String?, startOffer: StartOffer, strings: Strings = .main) {
        title = strings("Your break ended \(minutes) minutes ago")
        body = Self.readyToFocus(on: taskTitle, in: strings)
        self.startOffer = startOffer
        offersMoreTime = false
    }

    public init(
        completed: SessionPhase,
        next: SessionPhase,
        taskTitle: String? = nil,
        nextHasStarted: Bool = false,
        startOffer: StartOffer? = nil,
        reachedGoal: Int? = nil,
        strings: Strings = .main
    ) {
        self.startOffer = startOffer
        offersMoreTime = false
        offersPostponement = completed == .focus && next.isBreak
        switch completed {
        case .focus:
            title = reachedGoal.map { goal in
                goal == 1
                    ? strings("Daily goal reached: \(goal) session")
                    : strings("Daily goal reached: \(goal) sessions")
            } ?? strings("Focus session done")
        case .shortBreak, .longBreak:
            title = strings("Break is over")
        }
        switch next {
        case .focus where nextHasStarted:
            body = taskTitle.map { strings("Focus has started: \($0)") } ?? strings("Focus has started.")
        case .focus:
            body = Self.readyToFocus(on: taskTitle, in: strings)
        case .shortBreak:
            body = strings("Time for a short break.")
        case .longBreak:
            body = strings("Time for a long break.")
        }
    }

    private static func readyToFocus(on taskTitle: String?, in strings: Strings) -> String {
        taskTitle.map { strings("Ready to focus on \($0)?") } ?? strings("Ready to focus?")
    }
}
