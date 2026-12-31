import Foundation
import PomodoroCore
import XCTest

final class ShortcutKeysTests: XCTestCase {
    private func text(_ keyCode: Int, _ modifiers: ShortcutKeys.Modifiers, _ characters: String) -> String? {
        ShortcutKeys(keyCode: keyCode, modifiers: modifiers, characters: characters)?.text
    }

    func testKeysAreWrittenTheWayMenusWriteThem() {
        XCTAssertEqual(ShortcutKeys.timer.text, "⌃⌥⌘P")
        XCTAssertEqual(ShortcutKeys.task.text, "⌃⌥⌘N")
        XCTAssertEqual(text(40, [.command, .shift, .control, .option], "k"), "⌃⌥⇧⌘K")
        XCTAssertEqual(text(49, [.control, .option], " "), "⌃⌥Space")
        XCTAssertEqual(text(96, [.control, .command], "\u{F708}"), "⌃⌘F5")
        XCTAssertEqual(text(126, [.control, .command], "\u{F700}"), "⌃⌘↑")
        XCTAssertEqual(text(43, [.control, .command], ","), "⌃⌘,")
    }

    func testKeysThatWouldGetInTheWayAreRefused() {
        XCTAssertNil(text(40, [], "k"))
        XCTAssertNil(text(40, [.command], "k"))
        XCTAssertNil(text(40, [.shift, .option], "k"))
        XCTAssertNil(text(200, [.control, .command], "k"))
        XCTAssertNil(text(114, [.control, .command], "\u{F746}"))
        XCTAssertNil(text(40, [.control, .command], ""))
    }

    func testKeysTheAppUsesAreKnown() throws {
        XCTAssertTrue(try XCTUnwrap(ShortcutKeys(keyCode: 45, modifiers: [.option, .command], characters: "n")).isUsedInTheApp)
        XCTAssertFalse(ShortcutKeys.task.isUsedInTheApp)
    }

    func testKeysAreReadBackAndDamagedOnesAreRefused() throws {
        let keys = try XCTUnwrap(ShortcutKeys(keyCode: 40, modifiers: [.control, .command], characters: "k"))
        XCTAssertEqual(try JSONDecoder().decode(ShortcutKeys.self, from: JSONEncoder().encode(keys)), keys)
        for damaged in [
            #"{"keyCode":-1,"modifiers":4352,"key":"K"}"#,
            #"{"keyCode":40,"modifiers":0,"key":"K"}"#,
            #"{"keyCode":40,"modifiers":4352,"key":""}"#
        ] {
            XCTAssertThrowsError(try JSONDecoder().decode(ShortcutKeys.self, from: Data(damaged.utf8)))
        }
    }

    @MainActor
    func testChangedKeysSurviveRelaunchAndAreAnnounced() throws {
        let suite = "ShortcutKeysTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AppPreferences(defaults: defaults)
        var changes: [Bool] = []
        preferences.onGlobalShortcutChange = { changes.append($0) }
        let keys = try XCTUnwrap(ShortcutKeys(keyCode: 40, modifiers: [.control, .command], characters: "k"))
        preferences.setKeys(keys, for: .timer)
        preferences.setKeys(keys, for: .timer)
        XCTAssertEqual(changes, [true])
        XCTAssertEqual(AppPreferences(defaults: defaults).keys(for: .timer), keys)
        XCTAssertEqual(AppPreferences(defaults: defaults).keys(for: .task), .task)
        preferences.pauseGlobalShortcuts(true)
        preferences.pauseGlobalShortcuts(false)
        XCTAssertEqual(changes, [true, false, true])
        preferences.setUsesGlobalShortcut(false)
        preferences.pauseGlobalShortcuts(false)
        XCTAssertEqual(changes, [true, false, true, false, false])
        defaults.set(Data("damaged".utf8), forKey: "timerShortcut")
        XCTAssertEqual(AppPreferences(defaults: defaults).keys(for: .timer), .timer)
    }
}
