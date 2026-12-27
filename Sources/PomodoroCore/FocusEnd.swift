import Foundation

public struct FocusEnd: Equatable, Identifiable, Sendable {
    static let shortestFocus: TimeInterval = 10 * 60
    static let choiceCount = 4

    public let time: Date
    public let minutes: Int

    public var id: Date { time }

    public static func choices(after now: Date, calendar: Calendar = .autoupdatingCurrent) -> [FocusEnd] {
        guard let hour = calendar.dateInterval(of: .hour, for: now)?.start else { return [] }
        return (1...(choiceCount + 2))
            .map { hour.addingTimeInterval(TimeInterval($0) * 30 * 60) }
            .filter { $0.timeIntervalSince(now) >= shortestFocus }
            .prefix(choiceCount)
            .map { FocusEnd(time: $0, minutes: Int(($0.timeIntervalSince(now) / 60).rounded(.up))) }
    }
}
