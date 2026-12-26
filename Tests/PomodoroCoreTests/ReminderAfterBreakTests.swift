import XCTest
@testable import PomodoroCore

@MainActor
final class ReminderAfterBreakTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var alerts: [SessionAlert] = []
    private var isAwake = false
    private var reminds = true
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "ReminderAfterBreakTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var model = AppModel(
        controller: TimerController(timeSource: TimeSource(
            date: { [unowned self] in self.date },
            uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
        )),
        tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
        saveTimer: { _ in },
        postAlert: { [unowned self] in self.alerts.append($0) },
        setKeepAwake: { [unowned self] in self.isAwake = $0 },
        remindsAfterBreak: { [unowned self] in self.reminds }
    )

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func pass(_ seconds: TimeInterval) {
        date += seconds
        model.tick()
    }

    private func finishBreak() {
        model.controller.skip()
        model.controller.toggle()
        pass(300)
        XCTAssertEqual(alerts.map(\.title), ["Break is over"])
    }

    private var reminders: [SessionAlert] { alerts.filter { $0.title == "Your break ended 5 minutes ago" } }

    func testRemindsOnceFiveMinutesAfterTheBreak() {
        model.tracker.addTask(titled: "Write report")
        finishBreak()
        XCTAssertTrue(isAwake)
        pass(299)
        XCTAssertEqual(reminders, [])
        pass(1)
        XCTAssertEqual(reminders.map(\.body), ["Ready to focus on Write report?"])
        XCTAssertFalse(isAwake)
        pass(300)
        pass(300)
        XCTAssertEqual(reminders.count, 1)
    }

    func testReminderCanStartTheFocus() throws {
        finishBreak()
        pass(300)
        let offer = try XCTUnwrap(reminders.first?.startOffer)
        pass(60)
        model.accept(offer)
        XCTAssertEqual(model.controller.timer.phase, .focus)
        XCTAssertTrue(model.controller.timer.isRunning)
    }

    func testStaysQuietOnceFocusOrAnotherBreakHasBegun() {
        for act in [model.controller.toggle, model.controller.skip] {
            alerts = []
            model.controller.resetCycle()
            finishBreak()
            pass(100)
            act()
            pass(250)
            XCTAssertEqual(isAwake, model.controller.timer.isRunning)
            pass(100)
            XCTAssertEqual(reminders, [])
        }
    }

    func testStaysQuietWhenTurnedOff() {
        reminds = false
        finishBreak()
        XCTAssertFalse(isAwake)
        pass(300)
        XCTAssertEqual(reminders, [])
    }

    func testTurningItOffWhileWaitingStopsTheReminder() {
        finishBreak()
        reminds = false
        pass(100)
        XCTAssertFalse(isAwake)
        reminds = true
        pass(300)
        XCTAssertEqual(reminders, [])
    }

    func testDoesNotRemindLongAfterwardsWhenTheMacWakes() {
        finishBreak()
        pass(3600)
        XCTAssertEqual(reminders, [])
        XCTAssertFalse(isAwake)
    }

    func testFocusEndingDoesNotRemind() {
        model.controller.toggle()
        pass(1500)
        pass(300)
        XCTAssertEqual(alerts.map(\.title), ["Focus session done"])
    }

    func testChoiceIsOffAtFirstAndKept() throws {
        let name = folder.lastPathComponent
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = AppPreferences(defaults: defaults)
        XCTAssertFalse(preferences.remindsAfterBreak)
        preferences.setRemindsAfterBreak(true)
        XCTAssertTrue(AppPreferences(defaults: defaults).remindsAfterBreak)
    }
}
