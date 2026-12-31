import XCTest
@testable import PomodoroCore

@MainActor
final class DaySummaryTests: XCTestCase {
    private let suite = "DaySummaryTests-\(UUID().uuidString)"
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "DaySummaryTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var isOn = true
    private var alerts: [SessionAlert] = []
    private lazy var model = AppModel(
        controller: TimerController(timeSource: TimeSource(
            date: { [unowned self] in self.date },
            uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
        )),
        tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
        saveTimer: { _ in },
        postAlert: { [unowned self] in self.alerts.append($0) },
        setKeepAwake: { _ in },
        daySummary: DaySummary(defaults: defaults, timeZone: { .gmt }, isOn: { [unowned self] in self.isOn })
    )

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: suite)
    }

    private func pass(minutes: Double) {
        date += minutes * 60
        model.tick()
    }

    private func focus() {
        while model.controller.timer.phase != .focus { model.controller.skip() }
        model.controller.toggle()
        pass(minutes: 25)
    }

    private var summaries: [SessionAlert] {
        alerts.filter { $0.title.hasPrefix("Today: ") }
    }

    func testSumsUpTheDayOnceFromSix() throws {
        let report = try XCTUnwrap(model.tracker.addTask(titled: "Write report"))
        focus()
        focus()
        model.tracker.toggleDone(report.id, at: date)
        XCTAssertNotNil(model.tracker.addTask(titled: "Read book"))
        focus()
        pass(minutes: 60)
        XCTAssertEqual(summaries, [])
        pass(minutes: 10 * 60)
        XCTAssertEqual(summaries.map(\.title), ["Today: 3 sessions, 1 h 15 min"])
        XCTAssertEqual(summaries.map(\.body), ["1 task done today · Most on Write report: 50 min"])
        XCTAssertEqual(summaries.map(\.startOffer), [nil])
        focus()
        pass(minutes: 30)
        XCTAssertEqual(summaries.count, 1)
    }

    func testWaitsUntilFocusAndItsOwnAlertAreOver() {
        focus()
        pass(minutes: 11 * 60)
        XCTAssertEqual(summaries, [])
        model.controller.skip()
        model.controller.toggle()
        pass(minutes: 20)
        XCTAssertEqual(summaries, [])
        pass(minutes: 5)
        XCTAssertEqual(alerts.last?.title, "Focus session done")
        pass(minutes: 0.5)
        XCTAssertEqual(summaries, [])
        pass(minutes: 1)
        XCTAssertEqual(summaries.map(\.title), ["Today: 2 sessions, 50 min"])
        XCTAssertEqual(summaries.map(\.body), [""])
    }

    func testStaysQuietWithoutFocusOrWhenItIsOff() {
        pass(minutes: 13 * 60)
        focus()
        pass(minutes: 60)
        XCTAssertEqual(summaries, [])
        isOn = false
        pass(minutes: 10 * 60)
        focus()
        pass(minutes: 13 * 60)
        XCTAssertEqual(summaries, [])
    }

    func testChoiceIsOffAtFirstAndKept() {
        XCTAssertFalse(AppPreferences(defaults: defaults).sumsUpTheDay)
        AppPreferences(defaults: defaults).setSumsUpTheDay(true)
        XCTAssertTrue(AppPreferences(defaults: defaults).sumsUpTheDay)
    }
}
