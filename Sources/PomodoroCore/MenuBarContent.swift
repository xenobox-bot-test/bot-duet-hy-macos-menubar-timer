import Foundation

public enum MenuBarContent: String, CaseIterable, Codable, Sendable {
    case icon
    case minutesLeft
    case timeLeft
    case endTime
    case today
    case task

    static let longestTitle = 20

    public func text(
        timeLeft: String,
        minutesLeft: String,
        endTime: String? = nil,
        today: String? = nil,
        taskTitle: String?
    ) -> String? {
        switch self {
        case .icon: return nil
        case .minutesLeft: return minutesLeft
        case .timeLeft: return timeLeft
        case .endTime: return endTime ?? timeLeft
        case .today: return [timeLeft, today].compactMap { $0 }.joined(separator: " · ")
        case .task: return [timeLeft, taskTitle.map(Self.shortened)].compactMap { $0 }.joined(separator: " ")
        }
    }

    private static func shortened(_ title: String) -> String {
        guard title.count > longestTitle else { return title }
        return title.prefix(longestTitle - 1).trimmingCharacters(in: .whitespaces) + "…"
    }
}
