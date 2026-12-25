import Foundation

@MainActor
enum Settling {
    private static let interval: TimeInterval = 0.02
    private static let repeats = 3
    private static let limit: TimeInterval = 2

    static func wait<Snapshot: Equatable>(_ name: String, isReady: (Snapshot) -> Bool, _ snapshot: () throws -> Snapshot) rethrows {
        let start = Date()
        var last = try snapshot()
        var matches = 1
        while Date().timeIntervalSince(start) < limit {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: interval))
            let next = try snapshot()
            matches = next == last ? matches + 1 : 1
            last = next
            if matches >= repeats, isReady(next) { return }
        }
        print("[settling] \(name) kept changing or stayed empty for \(limit) seconds")
    }
}
