import XCTest
@testable import PomodoroCore

@MainActor
final class GoalAlertTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var alerts: [SessionAlert] = []
    private var goal = 2
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "GoalAlertTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var model = AppModel(
        controller: TimerController(timeSource: TimeSource(
            date: { [unowned self] in self.date },
            uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
        )),
        tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
        saveTimer: { _ in },
        postAlert: { [unowned self] in self.alerts.append($0) },
        setKeepAwake: { _ in },
        dailyGoal: { [unowned self] in self.goal }
    )

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func finishFocus() -> String? {
        model.controller.startFocus()
        date += 1500
        model.tick()
        return alerts.last?.title
    }

    func testTellsOnceADayWhenTheGoalIsReached() {
        XCTAssertEqual(finishFocus(), "Focus session done")
        XCTAssertEqual(finishFocus(), "Daily goal reached: 2 sessions")
        XCTAssertEqual(alerts.last?.startOffer?.phase, .shortBreak)
        XCTAssertEqual(finishFocus(), "Focus session done")
        date += 2 * 24 * 3600
        XCTAssertEqual(finishFocus(), "Focus session done")
        XCTAssertEqual(finishFocus(), "Daily goal reached: 2 sessions")
    }

    func testBreaksAndNoGoalSayNothingAboutIt() {
        goal = 0
        XCTAssertEqual(finishFocus(), "Focus session done")
        goal = 1
        model.controller.toggle()
        date += 300
        model.tick()
        XCTAssertEqual(alerts.last?.title, "Break is over")
    }
}
