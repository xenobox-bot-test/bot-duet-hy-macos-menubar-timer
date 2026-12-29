import Foundation

public enum AppLink: Equatable, Sendable {
    public static let scheme = "pomodorobar"
    static let longestTitle = 200

    case start
    case pause
    case add(title: String)

    public init?(_ url: URL) {
        guard
            url.scheme?.lowercased() == Self.scheme,
            let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        switch parts.host?.lowercased() {
        case "start": self = .start
        case "pause": self = .pause
        case "add":
            let words = (parts.queryItems?.first { $0.name == "title" }?.value ?? "").split(whereSeparator: \.isWhitespace)
            guard !words.isEmpty else { return nil }
            self = .add(title: String(words.joined(separator: " ").prefix(Self.longestTitle)))
        default: return nil
        }
    }
}
