import Foundation

public struct SessionSearch: Equatable, Sendable {
    public static let smallestLog = 10

    public let indices: [Int]
    private let time: TimeInterval

    public init?(_ query: String, in data: TrackerData) {
        let words = TaskSearch.words(in: query)
        guard !words.isEmpty else { return nil }
        let tasks = words.map { word in
            Set(data.tasks.filter { $0.title.localizedStandardContains(word) }.map(\.id))
        }
        indices = data.sessions.indices.filter { index in
            let session = data.sessions[index]
            guard session.phase == .focus else { return false }
            return zip(words, tasks).allSatisfy { word, tasks in
                session.taskID.map(tasks.contains) ?? false || session.note?.localizedStandardContains(word) ?? false
            }
        }
        time = indices.reduce(0) { $0 + data.sessions[$1].duration }
    }

    public func summary(in strings: Strings = .main) -> String {
        DailyStatistics.summary(count: indices.count, time: time, in: strings)
    }
}
