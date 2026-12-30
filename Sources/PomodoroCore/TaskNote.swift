import Foundation

public struct TaskNote: Equatable, Sendable {
    public struct Step: Equatable, Identifiable, Sendable {
        public let id: Int
        public let title: String
        public let isDone: Bool
    }

    public let text: String?
    public let steps: [Step]

    public init(_ note: String) {
        let lines = Self.lines(of: note)
        steps = lines.enumerated().compactMap { Self.step(in: $1, at: $0) }
        let text = lines.enumerated()
            .filter { Self.step(in: $1, at: $0) == nil }
            .map(\.element)
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.text = text.isEmpty ? nil : text
    }

    public func progress(in strings: Strings = .main) -> String? {
        guard !steps.isEmpty else { return nil }
        let done = steps.filter(\.isDone).count
        return strings("\(done) of \(steps.count) steps done")
    }

    static func toggling(_ id: Int, in note: String) -> String {
        rewriting(note) { step in step.id == id ? !step.isDone : nil }
    }

    static func adding(_ text: String, to note: String?) -> String? {
        let added = TaskLines.tasks(in: text).flatMap { line in
            ["- [ ] \(line.title)"] + (line.note.map(lines) ?? [])
        }
        guard !added.isEmpty else { return nil }
        guard let note else { return added.joined(separator: "\n") }
        var result = lines(of: note)
        result.insert(contentsOf: added, at: TaskNote(note).steps.last.map { $0.id + 1 } ?? result.count)
        return result.joined(separator: "\n")
    }

    static func reopening(_ note: String) -> String {
        rewriting(note) { step in step.isDone ? false : nil }
    }

    private static func rewriting(_ note: String, isDone: (Step) -> Bool?) -> String {
        lines(of: note).enumerated().map { index, line in
            guard let step = step(in: line, at: index), let done = isDone(step) else { return line }
            return "- [\(done ? "x" : " ")] \(step.title)"
        }
        .joined(separator: "\n")
    }

    private static func lines(of note: String) -> [String] {
        note.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
    }

    private static func step(in line: String, at index: Int) -> Step? {
        let line = line.trimmingCharacters(in: .whitespaces)
        guard line.hasPrefix("- ") else { return nil }
        let rest = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
        let box = rest.prefix(3).lowercased()
        let hasBox = box == "[x]" || box == "[ ]"
        let title = hasBox ? rest.dropFirst(3).trimmingCharacters(in: .whitespaces) : rest
        return title.isEmpty ? nil : Step(id: index, title: title, isDone: box == "[x]")
    }
}

extension TaskItem {
    public var nextStep: TaskNote.Step? {
        note.flatMap { TaskNote($0).steps.first { !$0.isDone } }
    }
}
