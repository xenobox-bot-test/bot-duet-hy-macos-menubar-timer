import Foundation

public struct FocusForecast: Equatable, Sendable {
    public let focusesLeft: Int
    public let timeLeft: TimeInterval

    public init?(data: TrackerData, timer: PomodoroTimer, now: Date) {
        let hasStarted = timer.phase == .focus && timer.status != .idle
        let firstID = hasStarted ? data.focusTaskID : data.activeTaskID
        let open = data.tasks.filter { !$0.isDone && ($0.estimatedFocuses ?? 0) > $0.completedFocuses }
        let ordered = open.filter { $0.id == firstID } + open.filter { $0.id != firstID }
        var lengths = ordered.flatMap { task in
            Array(
                repeating: task.focusLength ?? timer.configuration.focusDuration,
                count: (task.estimatedFocuses ?? 0) - task.completedFocuses
            )
        }
        focusesLeft = lengths.count
        guard focusesLeft > 0 else { return nil }
        if hasStarted, ordered.first?.id != firstID { lengths.insert(timer.phaseDuration, at: 0) }
        timeLeft = Self.time(for: lengths, after: timer, now: now)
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
        let end = now + time(
            for: Array(repeating: timer.duration(of: .focus), count: progress.target - progress.completed),
            after: timer,
            now: now
        )
        return calendar.isDate(end, inSameDayAs: now) ? end : nil
    }

    private static func time(for lengths: [TimeInterval], after timer: PomodoroTimer, now: Date) -> TimeInterval {
        var phase = timer.phase
        var inCycle = timer.completedFocusesInCycle
        var focuses = lengths[...]
        var length = timer.remaining(at: now)
        if phase == .focus, let first = focuses.popFirst(), timer.status == .idle { length = first }
        var total: TimeInterval = 0
        while true {
            total += length
            if phase == .focus {
                if focuses.isEmpty { return total }
                inCycle += 1
                phase = inCycle >= timer.configuration.focusesPerLongBreak ? .longBreak : .shortBreak
                length = timer.configuration.duration(of: phase)
            } else {
                if phase == .longBreak { inCycle = 0 }
                phase = .focus
                guard let next = focuses.popFirst() else { return total }
                length = next
            }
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
