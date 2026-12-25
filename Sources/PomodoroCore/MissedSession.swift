import Foundation

public struct MissedSession: Equatable, Sendable {
    public static let minutesRange = 1...180

    public enum Problem: Equatable, Sendable {
        case length
        case endsInTheFuture
    }

    public var taskID: UUID?
    public var endedAt: Date
    public var minutes: Int

    public init(taskID: UUID?, endedAt: Date, minutes: Int) {
        self.taskID = taskID
        self.endedAt = endedAt
        self.minutes = minutes
    }

    public func problem(at now: Date) -> Problem? {
        guard Self.minutesRange.contains(minutes) else { return .length }
        return endedAt > now ? .endsInTheFuture : nil
    }

    var duration: TimeInterval { TimeInterval(minutes) * 60 }

    public func overlaps(_ session: SessionRecord) -> Bool {
        endedAt.addingTimeInterval(-duration) < session.endedAt
            && session.endedAt.addingTimeInterval(-session.duration) < endedAt
    }
}

public struct AddedSession: Equatable, Sendable {
    public let session: SessionRecord
    let index: Int
}
