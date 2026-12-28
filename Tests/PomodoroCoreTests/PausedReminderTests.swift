import XCTest
@testable import PomodoroCore

@MainActor
final class PausedReminderTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var alerts: [SessionAlert] = []
    private var isAwake = false
    private var reminds = true
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PausedReminderTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var model = AppModel(
        controller: TimerController(timeSource: TimeSource(
            date: { [unowned self] in self.date },
            uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
        )),
        tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
        saveTimer: { _ in },
        postAlert: { [unowned self] in self.alerts.append($0) },
        setKeepAwake: { [unowned self] in self.isAwake = $0 },
        remindsWhenPaused: { [unowned self] in self.reminds }
    )

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func pass(_ seconds: TimeInterval) {
        date += seconds
        model.tick()
    }

    private func pauseFocus() {
        model.controller.toggle()
        pass(60)
        model.controller.toggle()
    }

    func testRemindsOnceForEachPause() {
        model.tracker.addTask(titled: "Write report")
        pauseFocus()
        XCTAssertTrue(isAwake)
        pass(599)
        XCTAssertEqual(alerts, [])
        pass(1)
        XCTAssertEqual(alerts.map(\.title), ["Focus has been paused for 10 minutes"])
        XCTAssertEqual(alerts.map(\.body), ["Ready to focus on Write report?"])
        XCTAssertEqual(alerts.map(\.offersResume), [true])
        XCTAssertFalse(isAwake)
        pass(600)
        XCTAssertEqual(alerts.count, 1)
        model.controller.toggle()
        model.controller.toggle()
        pass(600)
        XCTAssertEqual(alerts.count, 2)
    }

    func testTheAlertResumesOnlyAPausedFocus() {
        model.resumeFocus()
        XCTAssertEqual(model.controller.timer.status, .idle)
        pauseFocus()
        pass(600)
        model.resumeFocus()
        XCTAssertEqual(model.controller.timer.endsAt, date + 1440)
        model.resumeFocus()
        XCTAssertTrue(model.controller.timer.isRunning)
    }

    func testStaysQuietWhenFocusGoesOnOrIsStopped() {
        pauseFocus()
        pass(300)
        model.controller.toggle()
        pass(600)
        XCTAssertTrue(isAwake)
        model.controller.toggle()
        model.controller.resetPhase()
        pass(1)
        XCTAssertFalse(isAwake)
        pass(600)
        XCTAssertEqual(alerts, [])
    }

    func testPausedBreaksAndTurnedOffRemindersStayQuiet() {
        model.controller.skip()
        model.controller.toggle()
        model.controller.toggle()
        XCTAssertFalse(isAwake)
        pass(600)
        model.controller.skip()
        reminds = false
        pauseFocus()
        XCTAssertFalse(isAwake)
        pass(600)
        XCTAssertEqual(alerts, [])
    }

    func testTurningItOffWhileWaitingStopsTheReminder() {
        pauseFocus()
        pass(300)
        reminds = false
        pass(1)
        XCTAssertFalse(isAwake)
        reminds = true
        pass(400)
        XCTAssertEqual(alerts, [])
    }

    func testDoesNotRemindLongAfterwardsWhenTheMacWakes() {
        pauseFocus()
        pass(3600)
        XCTAssertEqual(alerts, [])
        XCTAssertFalse(isAwake)
    }

    func testChoiceIsOffAtFirstAndKept() throws {
        let suite = folder.lastPathComponent
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AppPreferences(defaults: defaults)
        XCTAssertFalse(preferences.remindsWhenPaused)
        preferences.setRemindsWhenPaused(true)
        XCTAssertTrue(AppPreferences(defaults: defaults).remindsWhenPaused)
    }
}
