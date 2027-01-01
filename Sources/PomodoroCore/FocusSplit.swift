import Foundation

public struct FocusSplit: Equatable, Sendable {
    static let shortestPart: TimeInterval = 60

    public let taskID: UUID
    let part: PomodoroTimer.Completion

    public var minutes: Int { Int(part.duration / 60) }

    func fits(_ timer: PomodoroTimer, elapsed: TimeInterval) -> Bool {
        part.duration >= Self.shortestPart
            && part.duration <= elapsed + 1
            && timer.phaseDuration - part.duration >= Self.shortestPart
    }
}
