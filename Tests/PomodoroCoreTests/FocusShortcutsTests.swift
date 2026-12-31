@testable import PomodoroCore
import XCTest

@MainActor
final class FocusShortcutsTests: XCTestCase {
    private struct Broken: Error {}

    private let suite = "FocusShortcutsTests-\(UUID().uuidString)"
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private var names: [String]? = ["Quiet on", "Quiet off"]
    private var ran: [String] = []
    private var ranWhileQuitting: [String] = []
    private var missing: Set<String> = []
    private lazy var shortcuts = makeShortcuts()

    private func makeShortcuts() -> FocusShortcuts {
        FocusShortcuts(
            app: ShortcutsApp(
                names: { @MainActor [unowned self] in
                    guard let names = self.names else { throw Broken() }
                    return names
                },
                run: { @MainActor [unowned self] name in
                    self.ran.append(name)
                    if self.missing.contains(name) { throw Broken() }
                },
                runWhileQuitting: { [unowned self] name in
                    MainActor.assumeIsolated { self.ranWhileQuitting.append(name) }
                }
            ),
            defaults: defaults
        )
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    private func update(_ steps: Bool...) async {
        for isFocusing in steps { shortcuts.update(isFocusing: isFocusing) }
        await shortcuts.lastRun?.value
    }

    func testRunsOnceWhenFocusStartsAndOnceWhenItStops() async {
        shortcuts.choose("Quiet on", for: .start)
        shortcuts.choose("Quiet off", for: .stop)
        await update(false, false)
        XCTAssertEqual(ran, [])
        await update(true, true, true)
        XCTAssertEqual(ran, ["Quiet on"])
        await update(false, false, true, false)
        XCTAssertEqual(ran, ["Quiet on", "Quiet off", "Quiet on", "Quiet off"])
    }

    func testRunsNothingUntilOneIsPicked() async {
        await update(true, false)
        XCTAssertEqual(ran, [])
        shortcuts.choose("Quiet off", for: .stop)
        await update(true, false)
        XCTAssertEqual(ran, ["Quiet off"])
        shortcuts.choose(nil, for: .stop)
        await update(true, false)
        XCTAssertEqual(ran, ["Quiet off"])
    }

    func testTheChoiceIsKept() {
        shortcuts.choose("Quiet on", for: .start)
        XCTAssertEqual(makeShortcuts().name(for: .start), "Quiet on")
        XCTAssertNil(makeShortcuts().name(for: .stop))
        shortcuts.choose(nil, for: .start)
        XCTAssertNil(makeShortcuts().name(for: .start))
    }

    func testAShortcutThatFailsIsNamedUntilItWorksAgain() async {
        shortcuts.choose("Quiet on", for: .start)
        missing = ["Quiet on"]
        await update(true)
        XCTAssertEqual(shortcuts.problem, .failed("Quiet on"))
        missing = []
        await update(false, true)
        XCTAssertNil(shortcuts.problem)
    }

    func testListsNamesInOrderAndKeepsOneThatIsGone() async {
        names = ["Quiet on", "", "Log 10", "Log 9", "Quiet on"]
        shortcuts.choose("Old one", for: .start)
        await shortcuts.refresh()
        XCTAssertEqual(shortcuts.available, ["Log 9", "Log 10", "Quiet on"])
        XCTAssertEqual(shortcuts.choices(for: .start), ["Old one", "Log 9", "Log 10", "Quiet on"])
        XCTAssertEqual(shortcuts.choices(for: .stop), ["Log 9", "Log 10", "Quiet on"])
        names = nil
        await shortcuts.refresh()
        XCTAssertEqual(shortcuts.problem, .unreadableList)
        XCTAssertEqual(shortcuts.available?.count, 3)
        names = []
        await shortcuts.refresh()
        XCTAssertNil(shortcuts.problem)
        XCTAssertEqual(shortcuts.available, [])
    }

    func testTheMacsOwnToolSaysWhenAShortcutIsMissing() async {
        let answered = expectation(description: "answer about a missing shortcut")
        Task {
            do {
                try await ShortcutsApp.system.run("No Such Shortcut")
                XCTFail("a missing shortcut ran")
            } catch {
                XCTAssertTrue(error is ShortcutsApp.Failure, "\(error)")
            }
            answered.fulfill()
        }
        await fulfillment(of: [answered], timeout: 20)
    }

    func testQuittingDuringFocusStopsItOnce() async {
        shortcuts.choose("Quiet off", for: .stop)
        shortcuts.stopBeforeQuitting()
        XCTAssertEqual(ranWhileQuitting, [])
        await update(true)
        shortcuts.stopBeforeQuitting()
        shortcuts.stopBeforeQuitting()
        XCTAssertEqual(ranWhileQuitting, ["Quiet off"])
        XCTAssertEqual(ran, [])
    }
}
