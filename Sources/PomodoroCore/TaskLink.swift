import Foundation

public enum TaskLink {
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    private static let longestName = 40

    public static func url(in title: String) -> URL? {
        urls(in: title).first
    }

    public static func urls(in text: String) -> [URL] {
        guard text.contains(".") || text.contains("://") else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var seen: Set<URL> = []
        return (detector?.matches(in: text, range: range) ?? [])
            .compactMap(\.url)
            .filter { ["http", "https"].contains($0.scheme?.lowercased()) && seen.insert($0).inserted }
    }

    public static func name(of url: URL) -> String {
        let address = url.absoluteString
        let name = address.range(of: "://").map { String(address[$0.upperBound...]) } ?? address
        let trimmed = name.hasSuffix("/") ? String(name.dropLast()) : name
        return trimmed.count > longestName ? String(trimmed.prefix(longestName)) + "…" : trimmed
    }
}
