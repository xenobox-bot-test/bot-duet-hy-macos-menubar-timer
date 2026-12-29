import XCTest
@testable import PomodoroCore

@MainActor
final class DueReminderTests: XCTestCase {
    private let suite = "DueReminderTests-\(UUID().uuidString)"
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "DueReminderTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var isOn = true
    private var alerts: [SessionAlert] = []
    private let today = DueDay(year: 2026, month: 5, day: 9)
    private lazy var model = makeModel()

    private func makeModel() -> AppModel {
        AppModel(
            controller: TimerController(timeSource: TimeSource(
                date: { [unowned self] in self.date },
                uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
            )),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            saveTimer: { _ in },
            postAlert: { [unowned self] in self.alerts.append($0) },
            setKeepAwake: { _ in },
            dueReminder: DueReminder(defaults: defaults, timeZone: { .gmt }, isOn: { [unowned self] in self.isOn })
        )
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: suite)
    }

    private func pass(hours: Double) {
        date += hours * 3600
        model.tick()
    }

    private func add(_ title: String, due day: DueDay?) throws {
        let task = try XCTUnwrap(model.tracker.addTask(titled: title))
        model.tracker.setDueDay(day, for: task.id)
    }

    func testNamesDueTasksOnceADayFromNine() throws {
        try add("Send report", due: today)
        try add("Pay rent", due: today.adding(days: -1))
        try add("Plan trip", due: today.adding(days: 1))
        try add("Read book", due: nil)
        pass(hours: 2.5)
        XCTAssertEqual(alerts, [])
        pass(hours: 0.5)
        XCTAssertEqual(alerts.map(\.title), ["Tasks due by today: 2"])
        XCTAssertEqual(alerts.map(\.body), ["Send report, Pay rent"])
        XCTAssertEqual(alerts.map(\.startOffer), [nil])
        pass(hours: 5)
        model = makeModel()
        pass(hours: 1)
        XCTAssertEqual(alerts.count, 1)
        pass(hours: 18)
        XCTAssertEqual(alerts.map(\.body).last, "Send report, Pay rent, Plan trip")
        XCTAssertEqual(alerts.count, 2)
    }

    func testStaysQuietWhenNothingIsDueOrItIsOff() throws {
        try add("Plan trip", due: today.adding(days: 2))
        pass(hours: 4)
        try add("Send report", due: today)
        pass(hours: 1)
        XCTAssertEqual(alerts, [])
        isOn = false
        pass(hours: 24)
        XCTAssertEqual(alerts, [])
        isOn = true
        pass(hours: 1)
        XCTAssertEqual(alerts.map(\.body), ["Send report"])
    }

    func testLongListsAreCutAfterThreeNames() {
        XCTAssertEqual(SessionAlert(dueTasks: ["A", "B", "C"]).body, "A, B, C")
        XCTAssertEqual(SessionAlert(dueTasks: ["A", "B", "C", "D"]).body, "A, B, C, …")
    }

    func testChoiceIsOffAtFirstAndKept() {
        XCTAssertFalse(AppPreferences(defaults: defaults).remindsOfDueTasks)
        AppPreferences(defaults: defaults).setRemindsOfDueTasks(true)
        XCTAssertTrue(AppPreferences(defaults: defaults).remindsOfDueTasks)
    }
}
