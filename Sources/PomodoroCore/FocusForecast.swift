import Foundation

public struct FocusForecast: Equatable, Sendable {
    public let focusesLeft: Int
    public let timeLeft: TimeInterval

    public init?(data: TrackerData, timer: PomodoroTimer, now: Date) {
        let left = Dictionary(
            data.tasks.filter { !$0.isDone }.map { ($0.id, max(0, ($0.estimatedFocuses ?? 0) - $0.completedFocuses)) },
            uniquingKeysWith: { first, _ in first }
        )
        focusesLeft = left.values.reduce(0, +)
        guard focusesLeft > 0 else { return nil }
        let hasStarted = timer.phase == .focus && timer.status != .idle
        let currentCounts = !hasStarted || (data.focusTaskID.flatMap { left[$0] } ?? 0) > 0
        timeLeft = Self.time(for: focusesLeft + (currentCounts ? 0 : 1), after: timer, now: now)
    }

    public static func goalTime(
        for progress: GoalProgress,
        after timer: PomodoroTimer,
        now: Date,
        timeZone: TimeZone = .autoupdatingCurrent
    ) -> Date? {
        guard !progress.isReached else { return nil }
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = timeZone
        let end = now + time(for: progress.target - progress.completed, after: timer, now: now)
        return calendar.isDate(end, inSameDayAs: now) ? end : nil
    }

    private static func time(for focuses: Int, after timer: PomodoroTimer, now: Date) -> TimeInterval {
        var phase = timer.phase
        var inCycle = timer.completedFocusesInCycle
        var left = focuses
        var length = timer.remaining(at: now)
        var total: TimeInterval = 0
        while true {
            total += length
            switch phase {
            case .focus:
                left -= 1
                if left == 0 { return total }
                inCycle += 1
                phase = inCycle >= timer.configuration.focusesPerLongBreak ? .longBreak : .shortBreak
            case .shortBreak:
                phase = .focus
            case .longBreak:
                phase = .focus
                inCycle = 0
            }
            length = timer.configuration.duration(of: phase)
        }
    }

    public func text(
        at now: Date,
        locale: Locale,
        timeZone: TimeZone = .autoupdatingCurrent,
        in strings: Strings = .main
    ) -> String {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = timeZone
        let end = now.addingTimeInterval(timeLeft)
        guard calendar.isDate(end, inSameDayAs: now) else {
            let length = DailyStatistics.length(of: timeLeft, in: strings)
            return focusesLeft == 1
                ? strings("\(focusesLeft) session left, about \(length)")
                : strings("\(focusesLeft) sessions left, about \(length)")
        }
        let time = end.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone))
        return focusesLeft == 1
            ? strings("\(focusesLeft) session left, done around \(time)")
            : strings("\(focusesLeft) sessions left, done around \(time)")
    }
}
