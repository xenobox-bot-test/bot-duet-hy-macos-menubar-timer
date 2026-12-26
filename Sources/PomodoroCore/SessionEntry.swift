import Foundation

public struct SessionEntry: Equatable, Sendable {
    public static let minutesRange = 1...180

    public enum Problem: Equatable, Sendable {
        case length
        case endsInTheFuture
    }

    public var taskID: UUID?
    public var endedAt: Date
    public var minutes: Int
    public var note: String

    public init(taskID: UUID?, endedAt: Date, minutes: Int, note: String = "") {
        self.taskID = taskID
        self.endedAt = endedAt
        self.minutes = minutes
        self.note = note
    }

    public init(of session: SessionRecord) {
        self.init(
            taskID: session.taskID,
            endedAt: session.endedAt,
            minutes: Int(session.duration / 60),
            note: session.note ?? ""
        )
    }

    public func problem(at now: Date) -> Problem? {
        guard Self.minutesRange.contains(minutes) else { return .length }
        return endedAt > now ? .endsInTheFuture : nil
    }

    var savedNote: String? {
        let words = note.split(whereSeparator: \.isWhitespace)
        return words.isEmpty ? nil : words.joined(separator: " ")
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

public struct SavedSession: Hashable, Sendable {
    public let session: SessionRecord
    let index: Int

    public init(session: SessionRecord, index: Int) {
        self.session = session
        self.index = index
    }
}

public struct EditedSession: Equatable, Sendable {
    let before: SavedSession
    let after: SavedSession
}
