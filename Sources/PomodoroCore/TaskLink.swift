import Foundation

public enum TaskLink {
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    public static func url(in title: String) -> URL? {
        guard title.contains(".") || title.contains("://") else { return nil }
        let range = NSRange(title.startIndex..., in: title)
        return detector?.matches(in: title, range: range)
            .compactMap(\.url)
            .first { ["http", "https"].contains($0.scheme?.lowercased()) }
    }
}
