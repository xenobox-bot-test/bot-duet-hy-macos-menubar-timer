import Foundation

public struct EstimateReview: Equatable, Sendable {
    static let fewestTasks = 3

    public let planned: Int
    public let taken: Int

    public init?(tasks: [TaskItem]) {
        let finished = tasks.filter { $0.isDone && !$0.isDaily && $0.completedFocuses > 0 && ($0.estimatedFocuses ?? 0) > 0 }
        guard finished.count >= Self.fewestTasks else { return nil }
        planned = finished.reduce(0) { $0 + ($1.estimatedFocuses ?? 0) }
        taken = finished.reduce(0) { $0 + $1.completedFocuses }
    }

    public func text(in strings: Strings = .main) -> String {
        let percent = Int((Double(abs(taken - planned)) / Double(planned) * 100).rounded())
        let share = "\(percent)%"
        guard percent > 0 else { return strings("Planned \(planned) sessions, took \(taken)") }
        return taken > planned
            ? strings("Planned \(planned) sessions, took \(taken), \(share) more")
            : strings("Planned \(planned) sessions, took \(taken), \(share) fewer")
    }
}
