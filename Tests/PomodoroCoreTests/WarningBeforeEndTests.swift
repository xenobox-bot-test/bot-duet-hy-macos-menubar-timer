import XCTest
@testable import PomodoroCore

@MainActor
final class WarningBeforeEndTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var saved: PomodoroTimer?
    private var alerts: [SessionAlert] = []
    private var warns = true
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "WarningBeforeEndTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func launch(_ configuration: TimerConfiguration = .standard) -> AppModel {
        AppModel(
            controller: TimerController(
                configuration: configuration,
                savedTimer: saved,
                timeSource: TimeSource(
                    date: { [unowned self] in self.date },
                    uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
                )
            ),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            saveTimer: { [unowned self] in self.saved = $0 },
            postAlert: { [unowned self] in self.alerts.append($0) },
            setKeepAwake: { _ in },
            warnsBeforeEnd: { [unowned self] in self.warns }
        )
    }

    private func pass(_ seconds: TimeInterval, _ model: AppModel) {
        date += seconds
        model.controller.refresh()
    }

    private var warnings: Int { alerts.filter { $0.title == "1 minute of focus left" }.count }

    func testWarnsOnceOneMinuteBeforeFocusEnds() {
        let model = launch()
        model.tracker.addTask(titled: "Write report")
        model.controller.toggle()
        pass(1439, model)
        XCTAssertEqual(alerts, [])
        pass(1, model)
        XCTAssertEqual(alerts.map(\.title), ["1 minute of focus left"])
        XCTAssertEqual(alerts.map(\.body), ["Time to wrap up: Write report"])
        XCTAssertNil(alerts.first?.startOffer)
        for _ in 0..<59 { pass(1, model) }
        XCTAssertEqual(alerts.count, 1)
        pass(1, model)
        XCTAssertEqual(alerts.map(\.title), ["1 minute of focus left", "Focus session done"])
    }

    func testStaysQuietWhenTurnedOff() {
        warns = false
        let model = launch()
        model.controller.toggle()
        pass(1470, model)
        XCTAssertEqual(alerts, [])
    }

    func testBreaksAndOneMinuteSessionsDoNotWarn() {
        let model = launch(TimerConfiguration(
            focusDuration: 60,
            shortBreakDuration: 300,
            longBreakDuration: 900,
            focusesPerLongBreak: 4
        ))
        model.controller.toggle()
        pass(30, model)
        pass(30, model)
        model.controller.toggle()
        pass(270, model)
        pass(30, model)
        XCTAssertEqual(warnings, 0)
        XCTAssertEqual(alerts.count, 2)
    }

    func testExtendingWarnsAgainAtTheNewEnd() {
        let model = launch()
        model.controller.toggle()
        pass(1450, model)
        model.controller.changeLength(byMinutes: 5)
        pass(200, model)
        XCTAssertEqual(warnings, 1)
        pass(100, model)
        XCTAssertEqual(warnings, 2)
    }

    func testAlertAddsFiveMinutesAndCanDoItAgainAtTheNewEnd() throws {
        let model = launch()
        model.controller.toggle()
        pass(1450, model)
        XCTAssertEqual(alerts.last?.offersMoreTime, true)
        date += 10
        model.addMoreTime()
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 340))
        model.addMoreTime()
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 340))
        pass(290, model)
        XCTAssertEqual(warnings, 2)
        model.addMoreTime()
        pass(350, model)
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [2100])
    }

    func testAlertAddsTimeToAFocusPausedInItsLastMinute() {
        let model = launch()
        model.controller.toggle()
        pass(1460, model)
        model.controller.toggle()
        pass(600, model)
        model.addMoreTime()
        XCTAssertEqual(model.controller.timer.status, .paused(remaining: 340))
    }

    func testPressAfterTheFocusEndedChangesNothing() {
        let model = launch()
        model.addMoreTime()
        XCTAssertEqual(model.controller.timer.status, .idle)
        model.controller.toggle()
        pass(1450, model)
        date += 100
        model.addMoreTime()
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [1500])
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertEqual(model.controller.timer.status, .idle)
        model.controller.toggle()
        pass(270, model)
        model.addMoreTime()
        XCTAssertEqual(model.controller.timer.status, .running(endsAt: date + 30))
    }

    func testNoButtonWhenTheFocusIsAlreadyTheLongest() {
        let model = launch(TimerConfiguration(
            focusDuration: 180 * 60,
            shortBreakDuration: 300,
            longBreakDuration: 900,
            focusesPerLongBreak: 4
        ))
        model.controller.toggle()
        pass(179 * 60, model)
        XCTAssertEqual(alerts.map(\.offersMoreTime), [false])
    }

    func testPauseHoldsTheWarning() {
        let model = launch()
        model.controller.toggle()
        pass(1400, model)
        model.controller.toggle()
        pass(3600, model)
        XCTAssertEqual(warnings, 0)
        model.controller.toggle()
        pass(39, model)
        XCTAssertEqual(warnings, 0)
        pass(1, model)
        XCTAssertEqual(warnings, 1)
    }

    func testWakingAfterTheEndOnlySaysItIsDone() {
        let model = launch()
        model.controller.toggle()
        pass(600, model)
        pass(3600, model)
        XCTAssertEqual(alerts.map(\.title), ["Focus session done"])
    }

    func testChoiceIsOffAtFirstAndSurvivesRelaunch() throws {
        let suite = folder.lastPathComponent
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(AppPreferences(defaults: defaults).warnsBeforeEnd)
        AppPreferences(defaults: defaults).setWarnsBeforeEnd(true)
        XCTAssertTrue(AppPreferences(defaults: defaults).warnsBeforeEnd)
    }

    func testKoreanWarning() throws {
        let resources = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/ko.lproj")
        let strings = Strings(bundle: try XCTUnwrap(Bundle(url: resources)))
        let alert = SessionAlert(focusEndingSoonOn: "보고서", strings: strings)
        XCTAssertEqual(alert.title, "집중 시간이 1분 남았어요")
        XCTAssertEqual(alert.body, "마무리할 시간이에요: 보고서")
        XCTAssertEqual(SessionAlert(focusEndingSoonOn: nil, strings: strings).body, "이제 마무리할 시간이에요.")
    }
}
