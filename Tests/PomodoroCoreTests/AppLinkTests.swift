import XCTest
@testable import PomodoroCore

@MainActor
final class AppLinkTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "AppLinkTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var model = AppModel(
        controller: TimerController(),
        tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
        saveTimer: { _ in },
        postAlert: { _ in },
        setKeepAwake: { _ in }
    )

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func link(_ text: String) throws -> AppLink? {
        AppLink(try XCTUnwrap(URL(string: text)))
    }

    func testReadsEachCommand() throws {
        XCTAssertEqual(try link("pomodorobar://start"), .start)
        XCTAssertEqual(try link("PomodoroBar://Pause"), .pause)
        XCTAssertEqual(try link("pomodorobar://add?title=Write%20report%20/3"), .add(title: "Write report /3"))
        XCTAssertEqual(try link("pomodorobar://add?title=%EB%B3%B4%EA%B3%A0%EC%84%9C"), .add(title: "보고서"))
    }

    func testRefusesEverythingElse() throws {
        for text in [
            "https://start", "pomodorobar://", "pomodorobar://delete", "pomodorobar://add",
            "pomodorobar://add?title=", "pomodorobar://add?title=%20%0A", "pomodorobar://add?name=Mail", "pomodorobar:start"
        ] {
            XCTAssertNil(try link(text), text)
        }
    }

    func testATitleIsOneLineAndNotEndless() throws {
        XCTAssertEqual(try link("pomodorobar://add?title=Read%0Amail%09now"), .add(title: "Read mail now"))
        let long = String(repeating: "a", count: 5000)
        XCTAssertEqual(try link("pomodorobar://add?title=\(long)"), .add(title: String(repeating: "a", count: AppLink.longestTitle)))
    }

    func testCommandsRunTheAppAndRepeatingThemChangesNothing() throws {
        model.open(try XCTUnwrap(URL(string: "pomodorobar://add?title=Write%20report%20/3")))
        XCTAssertEqual(model.tracker.activeTask?.title, "Write report")
        XCTAssertEqual(model.tracker.activeTask?.estimatedFocuses, 3)
        let start = try XCTUnwrap(URL(string: "pomodorobar://start"))
        let pause = try XCTUnwrap(URL(string: "pomodorobar://pause"))
        for _ in 1...2 {
            model.open(start)
            XCTAssertTrue(model.controller.timer.isRunning)
        }
        for _ in 1...2 {
            model.open(pause)
            XCTAssertTrue(model.controller.timer.isPaused)
        }
        model.open(try XCTUnwrap(URL(string: "pomodorobar://delete")))
        XCTAssertEqual(model.tracker.data.tasks.count, 1)
        XCTAssertTrue(model.controller.timer.isPaused)
    }

    func testTheAppAsksForItsLinks() throws {
        let plist = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/Info.plist")
        let info = try XCTUnwrap(
            PropertyListSerialization.propertyList(from: Data(contentsOf: plist), format: nil) as? [String: Any]
        )
        let types = try XCTUnwrap(info["CFBundleURLTypes"] as? [[String: Any]])
        XCTAssertEqual(types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }, [AppLink.scheme])
    }
}
