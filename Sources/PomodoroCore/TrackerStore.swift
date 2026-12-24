import Foundation

public struct TrackerStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public static func applicationSupport() -> TrackerStore {
        TrackerStore(
            fileURL: URL.applicationSupportDirectory
                .appending(path: "PomodoroBar", directoryHint: .isDirectory)
                .appending(path: "tracker.json")
        )
    }

    public func load() throws -> TrackerData {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return TrackerData() }
        return try JSONDecoder().decode(TrackerData.self, from: Data(contentsOf: fileURL))
    }

    public func save(_ data: TrackerData) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try JSONEncoder().encode(data).write(to: fileURL, options: .atomic)
    }

    public func setAsideUnreadableFile() throws -> URL? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        let backup = fileURL.deletingPathExtension()
            .appendingPathExtension("unreadable-\(UUID().uuidString)")
            .appendingPathExtension("json")
        try FileManager.default.moveItem(at: fileURL, to: backup)
        return backup
    }
}
