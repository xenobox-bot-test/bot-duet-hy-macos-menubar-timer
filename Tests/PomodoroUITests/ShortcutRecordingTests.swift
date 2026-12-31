import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class ShortcutRecordingTests: XCTestCase {
    private let suite = "ShortcutRecordingTests-\(UUID().uuidString)"
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private lazy var preferences = AppPreferences(defaults: defaults)
    private lazy var recording = ShortcutRecording(preferences: preferences)
    private var isListening = true

    override func setUp() async throws {
        preferences.onGlobalShortcutChange = { [unowned self] in self.isListening = $0 }
    }

    override func tearDown() async throws {
        recording.stop()
        defaults.removePersistentDomain(forName: suite)
    }

    func testPressedKeysReplaceTheShortcut() {
        recording.toggle(.timer)
        XCTAssertEqual(recording.target, .timer)
        XCTAssertFalse(isListening)
        recording.press(40, [.control, .command], "k")
        XCTAssertNil(recording.target)
        XCTAssertTrue(isListening)
        XCTAssertEqual(preferences.keys(for: .timer).text, "⌃⌘K")
        XCTAssertEqual(preferences.keys(for: .task), .task)
    }

    func testUnusableKeysAreExplainedAndTheNextOnesCount() {
        recording.toggle(.timer)
        recording.press(40, [.command], "k")
        XCTAssertEqual(recording.problem, .tooFewKeys)
        recording.press(45, [.control, .option, .command], "n")
        XCTAssertEqual(recording.problem, .usedInTheApp)
        recording.press(1, [.option, .command], "s")
        XCTAssertEqual(recording.problem, .usedInTheApp)
        XCTAssertEqual(preferences.keys(for: .timer), .timer)
        recording.press(1, [.control, .command], "s")
        XCTAssertNil(recording.problem)
        XCTAssertEqual(preferences.keys(for: .timer).text, "⌃⌘S")
    }

    func testEscapeAndASecondClickKeepTheShortcut() {
        recording.toggle(.timer)
        recording.press(53, [], "\u{1B}")
        XCTAssertNil(recording.target)
        XCTAssertTrue(isListening)
        recording.toggle(.task)
        recording.toggle(.timer)
        XCTAssertEqual(recording.target, .timer)
        XCTAssertFalse(isListening)
        recording.toggle(.timer)
        XCTAssertNil(recording.target)
        recording.press(40, [.control, .command], "k")
        XCTAssertEqual(preferences.keys(for: .timer), .timer)
        XCTAssertTrue(isListening)
    }
}
