import Foundation

@MainActor
public final class DueReminder {
    private let once: OncePerDay
    private let isOn: () -> Bool

    public init(
        defaults: UserDefaults,
        timeZone: @escaping () -> TimeZone = { .autoupdatingCurrent },
        isOn: @escaping () -> Bool
    ) {
        once = OncePerDay(defaults: defaults, key: "lastDueReminder", hour: 9, timeZone: timeZone)
        self.isOn = isOn
    }

    func alert(for tracker: Tracker, at now: Date) -> SessionAlert? {
        guard isOn(), once.isDue(at: now) else { return nil }
        once.finish(at: now)
        let tasks = tracker.tasksDue(by: DueDay(now, timeZone: once.timeZone()))
        return tasks.isEmpty ? nil : SessionAlert(dueTasks: tasks.map(\.title))
    }
}
