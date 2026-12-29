import Foundation

public enum TaskLines {
    public struct Line: Equatable, Sendable {
        public let title: String
        public fileprivate(set) var note: String?

        public init(title: String, note: String? = nil) {
            self.title = title
            self.note = note
        }
    }

    public static func tasks(in text: String) -> [Line] {
        var tasks: [Line] = []
        var indent = 0
        for line in text.split(whereSeparator: \.isNewline) {
            guard let match = line.wholeMatch(
                of: #/(?<space>\s*)(?<mark>([-*•]\s+)?(\[(?<box>[ xX]?)\]\s+)?(\d{1,2}[.)]\s+)?)(?<title>.*)/#
            ) else { continue }
            let title = match.title.trimmingCharacters(in: .whitespaces)
            guard !title.isEmpty else { continue }
            let depth = match.space.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            if !tasks.isEmpty, depth > indent, !match.mark.isEmpty {
                let isDone = match.box?.lowercased() == "x"
                let step = "- [\(isDone ? "x" : " ")] \(title)"
                tasks[tasks.count - 1].note = [tasks[tasks.count - 1].note, step].compactMap { $0 }.joined(separator: "\n")
            } else {
                tasks.append(Line(title: title))
                indent = depth
            }
        }
        return tasks
    }
}
