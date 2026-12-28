import Foundation

public enum TaskSearch {
    public static let smallestList = 9

    public static func words(in query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    public static func tasks(_ tasks: [TaskItem], matching query: String) -> [TaskItem] {
        let words = words(in: query)
        guard !words.isEmpty else { return tasks }
        return tasks.filter { task in
            words.allSatisfy { word in
                task.title.localizedStandardContains(word) || task.note?.localizedStandardContains(word) == true
            }
        }
    }
}
