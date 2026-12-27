import Foundation

public struct TypedTask: Equatable, Sendable {
    public let title: String
    public let estimate: Int?

    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let match = trimmed.wholeMatch(of: #/(?<title>.*\S)\s+/\s?(?<number>[0-9]{1,2})/#.dotMatchesNewlines()),
           let count = Int(match.number), count > 0, TaskItem.estimateRange.contains(count) {
            title = String(match.title)
            estimate = count
        } else {
            title = trimmed
            estimate = nil
        }
    }

    var item: TaskItem { TaskItem(title: title, estimatedFocuses: estimate) }
}
