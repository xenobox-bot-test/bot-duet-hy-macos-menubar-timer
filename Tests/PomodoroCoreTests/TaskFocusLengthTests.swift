import XCTest
@testable import PomodoroCore

@MainActor
final class TaskFocusLengthTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "TaskFocusLengthTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var model = makeModel()

    private func makeModel() -> AppModel {
        AppModel(
            controller: TimerController(timeSource: TimeSource(
                date: { [unowned self] in self.date },
                uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
            )),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            saveTimer: { _ in },
            postAlert: { _ in },
            setKeepAwake: { _ in }
        )
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var minutes: Double { model.controller.timer.phaseDuration / 60 }

    func testTheTimerTakesTheLengthOfTheChosenTask() throws {
        let report = try XCTUnwrap(model.tracker.addTask(titled: "Write report /50m"))
        let mail = try XCTUnwrap(model.tracker.addTask(titled: "Answer mail /15분"))
        let plain = try XCTUnwrap(model.tracker.addTask(titled: "Read book"))
        XCTAssertEqual(minutes, 50)
        model.tracker.selectTask(mail.id)
        XCTAssertEqual(minutes, 15)
        model.tracker.selectTask(plain.id)
        XCTAssertEqual(minutes, 25)
        model.tracker.startFocus(on: report.id, with: model.controller)
        XCTAssertEqual(model.controller.timer.endsAt, date + 3000)
        XCTAssertEqual(model.controller.timer.configuration, .standard)
    }

    func testARunningFocusKeepsItsLength() throws {
        let report = try XCTUnwrap(model.tracker.addTask(titled: "Write report /50m"))
        let mail = try XCTUnwrap(model.tracker.addTask(titled: "Answer mail"))
        model.controller.toggle()
        model.tracker.selectTask(mail.id)
        model.tracker.setFocusMinutes(10, for: report.id)
        XCTAssertEqual(minutes, 50)
        date += 3000
        model.tick()
        XCTAssertEqual(model.tracker.data.sessions.map(\.duration), [3000])
        XCTAssertEqual(minutes, 5)
        model.controller.skip()
        XCTAssertEqual(minutes, 25)
    }

    func testTheLengthCanBeChangedAndTakenAwayAndIsSaved() throws {
        let id = try XCTUnwrap(model.tracker.addTask(titled: "Write report")).id
        for (chosen, expected) in [(45, 45), (500, 180), (0, 1)] {
            model.tracker.setFocusMinutes(chosen, for: id)
            XCTAssertEqual(minutes, Double(expected))
        }
        model.tracker.setFocusMinutes(45, for: id)
        XCTAssertEqual(makeModel().controller.timer.phaseDuration, 2700)
        model.tracker.setFocusMinutes(nil, for: id)
        XCTAssertEqual(minutes, 25)
    }

    func testLeavingOutTheTaskGivesTheUsualLengthBack() throws {
        let id = try XCTUnwrap(model.tracker.addTask(titled: "Write report /50m")).id
        model.tracker.toggleDone(id)
        XCTAssertEqual(minutes, 25)
        model.tracker.undoFinish()
        XCTAssertEqual(minutes, 50)
        model.tracker.removeTask(id)
        XCTAssertEqual(minutes, 25)
    }

    func testTypedLengthGoesWithTheOtherDetails() {
        let today = DueDay(year: 2026, month: 12, day: 30)
        for text in ["Write report /50m /3 @fri", "Write report @fri /50 min /3", "Write report /3 /50분 @금", "Write report /3 @fri /50M"] {
            let typed = TypedTask(text, today: today)
            XCTAssertEqual(typed?.title, "Write report", text)
            XCTAssertEqual(typed?.focusMinutes, 50, text)
            XCTAssertEqual(typed?.estimate, 3, text)
            XCTAssertEqual(typed?.dueDay, today.adding(days: 2), text)
        }
        for text in ["Run 50m", "Read a/50m", "/50m", "Wait /0m", "Wait /181m", "Wait /50x"] {
            XCTAssertNil(TypedTask(text, today: today)?.focusMinutes, text)
            XCTAssertEqual(TypedTask(text, today: today)?.title, text)
        }
    }

    func testForecastAddsTheLengthOfEachTask() {
        let long = TaskItem(title: "Write report", estimatedFocuses: 2, focusMinutes: 50)
        let usual = TaskItem(title: "Read book", estimatedFocuses: 1)
        func timeLeft(_ timer: PomodoroTimer, active: UUID?) -> TimeInterval? {
            FocusForecast(data: TrackerData(tasks: [usual, long], activeTaskID: active), timer: timer, now: date)?.timeLeft
        }
        XCTAssertEqual(timeLeft(PomodoroTimer(), active: long.id), 2 * 3000 + 1500 + 2 * 300)
        XCTAssertEqual(timeLeft(PomodoroTimer(), active: nil), 2 * 3000 + 1500 + 2 * 300)
        var onBreak = PomodoroTimer()
        onBreak.skip(at: date)
        XCTAssertEqual(timeLeft(onBreak, active: usual.id), 2 * 3000 + 1500 + 3 * 300)
    }

    func testChoicesKeepALengthThatIsNotCommon() {
        XCTAssertEqual(TaskItem(title: "Read book").focusMinuteChoices, TaskItem.commonFocusMinutes)
        let choices = TaskItem(title: "Read book", focusMinutes: 35).focusMinuteChoices
        XCTAssertEqual(choices, [10, 15, 20, 25, 30, 35, 40, 45, 50, 60, 90])
    }
}
