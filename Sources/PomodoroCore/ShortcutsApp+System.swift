import Foundation

extension ShortcutsApp {
    struct Failure: Error {
        let status: Int32
    }

    public static let system = ShortcutsApp(
        names: { try await output(of: ["list"]).components(separatedBy: .newlines) },
        run: { _ = try await output(of: ["run", $0]) },
        runWhileQuitting: { try? makeProcess(["run", $0]).run() }
    )

    private static func makeProcess(_ arguments: [String]) -> Process {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/shortcuts")
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        return process
    }

    private static func output(of arguments: [String]) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global().async {
                continuation.resume(with: Result {
                    let process = makeProcess(arguments)
                    let pipe = Pipe()
                    process.standardOutput = pipe
                    try process.run()
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    guard process.terminationStatus == 0 else { throw Failure(status: process.terminationStatus) }
                    return String(decoding: data, as: UTF8.self)
                })
            }
        }
    }
}
