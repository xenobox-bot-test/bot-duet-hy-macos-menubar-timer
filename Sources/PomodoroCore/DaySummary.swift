import Foundation

@MainActor
public final class DaySummary {
    static let quietTime: TimeInterval = 60

    private let once: OncePerDay
    private let isOn: () -> Bool

    public init(
        defaults: UserDefaults,
        timeZone: @escaping () -> TimeZone = { .autoupdatingCurrent },
        isOn: @escaping () -> Bool
    ) {
        once = OncePerDay(defaults: defaults, key: "lastDaySummary", hour: 18, timeZone: timeZone)
        self.isOn = isOn
    }

    func alert(for tracker: Tracker, timer: PomodoroTimer, at now: Date) -> SessionAlert? {
        guard isOn(), once.isDue(at: now), !(timer.isRunning && timer.phase == .focus) else { return nil }
        if let last = tracker.data.sessions.last, abs(now.timeIntervalSince(last.endedAt)) < Self.quietTime { return nil }
        once.finish(at: now)
        let calendar = once.calendar
        let day = DailyStatistics(sessions: tracker.data.sessions, day: now, calendar: calendar)
        guard day.focusCount > 0 else { return nil }
        let longest = TaskFocus.breakdown(of: tracker.data, days: 1, endingAt: now, calendar: calendar).first { $0.title != nil }
        return SessionAlert(day: day, tasksDone: tracker.tasksDone(on: now, calendar: calendar), longest: longest)
    }
}
