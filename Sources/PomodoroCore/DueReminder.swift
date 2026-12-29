import Foundation

@MainActor
public final class DueReminder {
    static let hour = 9
    static let lastDayKey = "lastDueReminder"

    private let defaults: UserDefaults
    private let timeZone: () -> TimeZone
    private let isOn: () -> Bool

    public init(
        defaults: UserDefaults,
        timeZone: @escaping () -> TimeZone = { .autoupdatingCurrent },
        isOn: @escaping () -> Bool
    ) {
        self.defaults = defaults
        self.timeZone = timeZone
        self.isOn = isOn
    }

    func alert(for tracker: Tracker, at now: Date) -> SessionAlert? {
        guard isOn() else { return nil }
        let zone = timeZone()
        let today = DueDay(now, timeZone: zone)
        let day = "\(today.year)-\(today.month)-\(today.day)"
        guard defaults.string(forKey: Self.lastDayKey) != day else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        guard calendar.component(.hour, from: now) >= Self.hour else { return nil }
        defaults.set(day, forKey: Self.lastDayKey)
        let tasks = tracker.tasksDue(by: today)
        return tasks.isEmpty ? nil : SessionAlert(dueTasks: tasks.map(\.title))
    }
}
