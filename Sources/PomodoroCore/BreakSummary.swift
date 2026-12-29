import Foundation

public struct BreakSummary: Equatable, Sendable {
    public let task: String?
    public let step: String?
    public let today: String?

    public static let empty = BreakSummary(task: nil, step: nil, today: nil)

    init(task: String?, step: String?, today: String?) {
        self.task = task
        self.step = step
        self.today = today
    }

    @MainActor
    public init(tracker: Tracker, goal: DailyGoal, now: Date, in strings: Strings = .main) {
        let next = tracker.activeTask.flatMap { $0.isDone ? nil : $0 }
        let day = DailyStatistics(sessions: tracker.data.sessions, day: now)
        task = next?.title
        step = next?.note.flatMap { TaskNote($0).steps.first { !$0.isDone }?.title }
        today = day.focusCount > 0 ? goal.progress(on: day)?.summary(in: strings) ?? day.summary(in: strings) : nil
    }
}
