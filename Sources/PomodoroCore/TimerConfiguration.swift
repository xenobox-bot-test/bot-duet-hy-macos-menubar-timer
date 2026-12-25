import Foundation

public struct TimerConfiguration: Codable, Equatable, Sendable {
    public let focusDuration: TimeInterval
    public let shortBreakDuration: TimeInterval
    public let longBreakDuration: TimeInterval
    public let focusesPerLongBreak: Int
    public let startsBreaksAutomatically: Bool
    public let startsFocusAutomatically: Bool

    public static let standard = TimerConfiguration(
        focusDuration: 25 * 60,
        shortBreakDuration: 5 * 60,
        longBreakDuration: 15 * 60,
        focusesPerLongBreak: 4
    )

    public init(
        focusDuration: TimeInterval,
        shortBreakDuration: TimeInterval,
        longBreakDuration: TimeInterval,
        focusesPerLongBreak: Int,
        startsBreaksAutomatically: Bool = false,
        startsFocusAutomatically: Bool = false
    ) {
        self.focusDuration = max(1, focusDuration)
        self.shortBreakDuration = max(1, shortBreakDuration)
        self.longBreakDuration = max(1, longBreakDuration)
        self.focusesPerLongBreak = max(1, focusesPerLongBreak)
        self.startsBreaksAutomatically = startsBreaksAutomatically
        self.startsFocusAutomatically = startsFocusAutomatically
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            focusDuration: try container.decode(TimeInterval.self, forKey: .focusDuration),
            shortBreakDuration: try container.decode(TimeInterval.self, forKey: .shortBreakDuration),
            longBreakDuration: try container.decode(TimeInterval.self, forKey: .longBreakDuration),
            focusesPerLongBreak: try container.decode(Int.self, forKey: .focusesPerLongBreak),
            startsBreaksAutomatically: try container.decodeIfPresent(Bool.self, forKey: .startsBreaksAutomatically) ?? false,
            startsFocusAutomatically: try container.decodeIfPresent(Bool.self, forKey: .startsFocusAutomatically) ?? false
        )
    }

    public func duration(of phase: SessionPhase) -> TimeInterval {
        switch phase {
        case .focus: return focusDuration
        case .shortBreak: return shortBreakDuration
        case .longBreak: return longBreakDuration
        }
    }

    public func startsAutomatically(_ phase: SessionPhase) -> Bool {
        phase.isBreak ? startsBreaksAutomatically : startsFocusAutomatically
    }
}
