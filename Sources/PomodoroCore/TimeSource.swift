import Foundation

public struct TimeSource {
    public let date: () -> Date
    public let uptime: () -> TimeInterval

    public init(date: @escaping () -> Date, uptime: @escaping () -> TimeInterval) {
        self.date = date
        self.uptime = uptime
    }

    public static func system() -> TimeSource {
        let origin = ContinuousClock.now
        return TimeSource(
            date: { Date() },
            uptime: { (ContinuousClock.now - origin) / .seconds(1) }
        )
    }
}
