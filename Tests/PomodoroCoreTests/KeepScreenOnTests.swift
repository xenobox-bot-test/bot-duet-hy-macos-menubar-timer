import XCTest
@testable import PomodoroCore

@MainActor
final class KeepScreenOnTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var changes: [Bool] = []
    private var isOn = true
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "KeepScreenOnTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var model = AppModel(
        controller: TimerController(timeSource: TimeSource(
            date: { [unowned self] in self.date },
            uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
        )),
        tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
        saveTimer: { _ in },
        postAlert: { _ in },
        setKeepAwake: { _ in },
        keepsScreenOn: { [unowned self] in self.isOn },
        setScreenOn: { [unowned self] in self.changes.append($0) }
    )

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func pass(_ seconds: TimeInterval) {
        date += seconds
        model.tick()
    }

    func testScreenStaysOnOnlyWhileFocusRuns() {
        pass(1)
        XCTAssertEqual(changes, [])
        model.controller.toggle()
        pass(1)
        pass(1)
        XCTAssertEqual(changes, [true])
        model.controller.toggle()
        pass(1)
        XCTAssertEqual(changes, [true, false])
        model.controller.toggle()
        pass(1500)
        XCTAssertEqual(changes, [true, false])
        model.controller.toggle()
        pass(1)
        XCTAssertEqual(model.controller.timer.phase, .shortBreak)
        XCTAssertEqual(changes, [true, false])
    }

    func testSettingWorksWhileFocusIsRunning() {
        isOn = false
        model.controller.toggle()
        pass(1)
        XCTAssertEqual(changes, [])
        isOn = true
        pass(1)
        XCTAssertEqual(changes, [true])
        isOn = false
        pass(1)
        XCTAssertEqual(changes, [true, false])
    }

    func testFocusThatFollowsABreakByItselfKeepsTheScreenOn() {
        model.controller.updateConfiguration(TimerConfiguration(
            focusDuration: 1500,
            shortBreakDuration: 300,
            longBreakDuration: 900,
            focusesPerLongBreak: 4,
            startsBreaksAutomatically: true,
            startsFocusAutomatically: true
        ))
        model.controller.toggle()
        pass(1)
        pass(1499)
        XCTAssertEqual(changes, [true, false])
        pass(300)
        XCTAssertEqual(model.controller.timer.phase, .focus)
        XCTAssertEqual(changes, [true, false, true])
    }
}
