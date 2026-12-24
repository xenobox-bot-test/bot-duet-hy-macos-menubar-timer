import Foundation
import Observation

@MainActor
@Observable
public final class DailyGoal {
    public static let range = 0...24
    static let key = "dailyFocusGoal"

    public private(set) var target: Int
    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
        self.target = Self.clamped(defaults.integer(forKey: Self.key))
    }

    public func setTarget(_ target: Int) {
        self.target = Self.clamped(target)
        defaults.set(self.target, forKey: Self.key)
    }

    public func progress(on day: DailyStatistics) -> GoalProgress? {
        GoalProgress(completed: day.focusCount, target: target)
    }

    private static func clamped(_ target: Int) -> Int {
        min(max(target, range.lowerBound), range.upperBound)
    }
}

public struct GoalProgress: Equatable, Sendable {
    public let completed: Int
    public let target: Int

    public init?(completed: Int, target: Int) {
        guard target > 0 else { return nil }
        self.completed = max(0, completed)
        self.target = target
    }

    public var isReached: Bool { completed >= target }

    public var fraction: Double { min(1, Double(completed) / Double(target)) }

    public func summary(in strings: Strings = .main) -> String {
        target == 1
            ? strings("\(completed) of \(target) session")
            : strings("\(completed) of \(target) sessions")
    }
}
