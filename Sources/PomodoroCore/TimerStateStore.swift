import Foundation

public struct TimerStateStore {
    static let key = "timerState"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func load() -> PomodoroTimer? {
        defaults.data(forKey: Self.key).flatMap {
            try? JSONDecoder().decode(PomodoroTimer.self, from: $0)
        }
    }

    public func save(_ timer: PomodoroTimer) {
        defaults.set(try? JSONEncoder().encode(timer), forKey: Self.key)
    }
}
