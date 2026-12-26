public struct LengthPreset: Hashable, Sendable {
    public let focusMinutes: Int
    public let shortBreakMinutes: Int
    public let longBreakMinutes: Int

    public static let all = [
        LengthPreset(focusMinutes: 15, shortBreakMinutes: 3, longBreakMinutes: 10),
        LengthPreset(focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15),
        LengthPreset(focusMinutes: 50, shortBreakMinutes: 10, longBreakMinutes: 30)
    ]

    public func applied(to configuration: TimerConfiguration) -> TimerConfiguration {
        TimerConfiguration(
            focusDuration: Double(focusMinutes * 60),
            shortBreakDuration: Double(shortBreakMinutes * 60),
            longBreakDuration: Double(longBreakMinutes * 60),
            focusesPerLongBreak: configuration.focusesPerLongBreak,
            startsBreaksAutomatically: configuration.startsBreaksAutomatically,
            startsFocusAutomatically: configuration.startsFocusAutomatically
        )
    }

    public func matches(_ configuration: TimerConfiguration) -> Bool {
        applied(to: configuration) == configuration
    }
}
