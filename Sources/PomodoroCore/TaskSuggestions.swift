import Foundation

public enum TaskSuggestions {
    static let shortestText = 2
    static let mostTasks = 3

    public static func finished(matching text: String, in tasks: [TaskItem]) -> [TaskItem] {
        let words = TaskSearch.words(in: text)
        guard words.joined().count >= shortestText else { return [] }
        var seen = Set(tasks.filter { !$0.isDone || $0.isDaily }.map { key(of: $0.title) })
        let matching = tasks.enumerated()
            .filter { _, task in task.isDone && words.allSatisfy { task.title.localizedStandardContains($0) } }
            .sorted { first, second in
                let days = (first.element.doneAt ?? .distantPast, second.element.doneAt ?? .distantPast)
                return days.0 == days.1 ? first.offset > second.offset : days.0 > days.1
            }
            .map(\.element)
            .filter { seen.insert(key(of: $0.title)).inserted }
        return Array(matching.prefix(mostTasks))
    }

    private static func key(of title: String) -> String {
        title.folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
    }
}
