import Foundation

public struct ConfigurationStore {
    private static let key = "timerConfiguration"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func load() -> TimerConfiguration {
        guard
            let data = defaults.data(forKey: Self.key),
            let configuration = try? JSONDecoder().decode(TimerConfiguration.self, from: data)
        else { return .standard }
        return configuration
    }

    public func save(_ configuration: TimerConfiguration) {
        defaults.set(try? JSONEncoder().encode(configuration), forKey: Self.key)
    }
}
