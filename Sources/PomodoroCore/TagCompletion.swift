import Foundation

public enum TagCompletion {
    static let mostTags = 3

    public static func names(finishing text: String, in tasks: [TaskItem]) -> [String] {
        guard let start = start(of: text), TaskTag(in: String(text[..<start])) == nil else { return [] }
        let typed = text[start...].dropFirst().lowercased()
        let names = TaskTag.groups(of: tasks)
            .filter { $0.tag.key.hasPrefix(typed) && $0.tag.key != typed }
            .map(\.tag.name)
        return Array(names.prefix(mostTags))
    }

    public static func finish(_ text: String, with name: String) -> String {
        guard let start = start(of: text) else { return text }
        return "\(text[..<start])#\(name) "
    }

    private static func start(of text: String) -> String.Index? {
        let start = text.lastIndex(where: \.isWhitespace).map(text.index(after:)) ?? text.startIndex
        return text[start...].hasPrefix("#") ? start : nil
    }
}
