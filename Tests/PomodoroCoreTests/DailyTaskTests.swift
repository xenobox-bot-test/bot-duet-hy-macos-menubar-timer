import XCTest
@testable import PomodoroCore

@MainActor
final class DailyTaskTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "DailyTaskTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = launch()
    private var now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func launch() -> Tracker {
        Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func at(_ hour: Int, daysLater days: Int = 0) -> Date {
        calendar.startOfDay(for: now) + TimeInterval(days * 24 + hour) * 3600
    }

    private func dailyTask(_ title: String = "Read mail") throws -> UUID {
        let task = try XCTUnwrap(tracker.addTask(titled: title))
        tracker.setRepetition(.everyDay, for: task.id)
        return task.id
    }

    func testAFinishedDailyTaskIsOpenAgainTheNextDay() throws {
        let id = try dailyTask()
        tracker.beginFocus()
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: at(22)))
        tracker.toggleDone(id, at: at(23))
        tracker.reopenDailyTasks(at: at(23), calendar: calendar)
        XCTAssertEqual(tracker.doneTasks.map(\.id), [id])
        tracker.reopenDailyTasks(at: at(0, daysLater: 1), calendar: calendar)
        XCTAssertEqual(tracker.openTasks.map(\.id), [id])
        XCTAssertNil(tracker.data.tasks[0].doneAt)
        XCTAssertEqual(tracker.data.tasks[0].completedFocuses, 0)
        XCTAssertEqual(tracker.data.sessions.map(\.taskID), [id])
        XCTAssertEqual(launch().data, tracker.data)
    }

    func testOtherTasksStayDone() throws {
        let once = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        let stopped = try dailyTask()
        for id in [once.id, stopped] { tracker.toggleDone(id, at: at(9)) }
        tracker.setRepetition(nil, for: stopped)
        tracker.reopenDailyTasks(at: at(9, daysLater: 3), calendar: calendar)
        XCTAssertEqual(tracker.doneTasks.count, 2)
        XCTAssertNil(tracker.data.tasks[1].repetition)
    }

    func testAWeekdayTaskWaitsForMonday() throws {
        let friday = try Date("2026-12-25T09:00:00+09:00", strategy: .iso8601)
        let weekday = try XCTUnwrap(tracker.addTask(titled: "Stand-up")).id
        tracker.setRepetition(.weekdays, for: weekday)
        let everyDay = try dailyTask()
        for id in [weekday, everyDay] { tracker.toggleDone(id, at: friday) }
        XCTAssertEqual(launch().data.tasks.map(\.repetition), [.weekdays, .everyDay])
        for daysLater in [1.0, 2] {
            tracker.reopenDailyTasks(at: friday + daysLater * 24 * 3600, calendar: calendar)
            XCTAssertEqual(tracker.openTasks.map(\.id), [everyDay])
        }
        tracker.reopenDailyTasks(at: friday + 3 * 24 * 3600, calendar: calendar)
        XCTAssertEqual(tracker.openTasks.map(\.id), [weekday, everyDay])
    }

    func testAWeeklyTaskComesBackOnItsWeekday() throws {
        let friday = try Date("2026-12-25T09:00:00+09:00", strategy: .iso8601)
        let id = try XCTUnwrap(tracker.addTask(titled: "Weekly report")).id
        tracker.setRepetition(.weekly(on: 6), for: id)
        XCTAssertEqual(launch().data.tasks.map(\.repetition), [.weekly(on: 6)])
        tracker.toggleDone(id, at: friday)
        for daysLater in 0...6 {
            tracker.reopenDailyTasks(at: friday + Double(daysLater) * 24 * 3600, calendar: calendar)
            XCTAssertTrue(tracker.openTasks.isEmpty, "\(daysLater)")
        }
        tracker.reopenDailyTasks(at: friday + 7 * 24 * 3600, calendar: calendar)
        XCTAssertEqual(tracker.openTasks.map(\.id), [id])
    }

    func testAWeeklyTaskComesBackLateWhenTheAppWasClosedThatDay() throws {
        let friday = try Date("2026-12-25T09:00:00+09:00", strategy: .iso8601)
        let id = try XCTUnwrap(tracker.addTask(titled: "Weekly report")).id
        tracker.setRepetition(.weekly(on: 2), for: id)
        tracker.toggleDone(id, at: friday)
        tracker.reopenDailyTasks(at: friday + 2 * 24 * 3600, calendar: calendar)
        XCTAssertTrue(tracker.openTasks.isEmpty)
        tracker.reopenDailyTasks(at: friday + 5 * 24 * 3600, calendar: calendar)
        XCTAssertEqual(tracker.openTasks.map(\.id), [id])
    }

    func testChangingTheRepetitionLeavesNothingOfTheOldOne() throws {
        let id = try dailyTask()
        for repetition in [TaskRepetition.weekly(on: 3), .weekdays, .weekly(on: 1), .everyDay] {
            tracker.setRepetition(repetition, for: id)
            XCTAssertEqual(tracker.data.tasks[0].repetition, repetition)
        }
        tracker.setRepetition(nil, for: id)
        XCTAssertNil(tracker.data.tasks[0].repetition)
    }

    func testWeekdaysStartWhereTheCalendarDoes() {
        var monday = calendar
        monday.firstWeekday = 2
        XCTAssertEqual(TaskRepetition.weekdayChoices(calendar: calendar), [1, 2, 3, 4, 5, 6, 7])
        XCTAssertEqual(TaskRepetition.weekdayChoices(calendar: monday), [2, 3, 4, 5, 6, 7, 1])
    }

    func testAnUnfinishedDailyTaskKeepsItsCount() throws {
        _ = try dailyTask()
        tracker.beginFocus()
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: at(22)))
        tracker.reopenDailyTasks(at: at(9, daysLater: 1), calendar: calendar)
        XCTAssertEqual(tracker.data.tasks[0].completedFocuses, 1)
    }

    func testDeletingAllCompletedKeepsDailyTasks() throws {
        let daily = try dailyTask()
        let once = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        for id in [daily, once.id] { tracker.toggleDone(id, at: at(9)) }
        tracker.removeDoneTasks()
        XCTAssertEqual(tracker.data.tasks.map(\.id), [daily])
    }

    func testTheAppReopensDailyTasksWhileItRunsAndWhenItStarts() throws {
        let id = try dailyTask()
        func model() -> AppModel {
            AppModel(
                controller: TimerController(timeSource: TimeSource(
                    date: { [unowned self] in self.now },
                    uptime: { [unowned self] in self.now.timeIntervalSinceReferenceDate }
                )),
                tracker: tracker,
                saveTimer: { _ in },
                postAlert: { _ in },
                setKeepAwake: { _ in }
            )
        }
        let running = model()
        tracker.toggleDone(id, at: now)
        running.tick()
        XCTAssertEqual(tracker.doneTasks.count, 1)
        now += 24 * 3600
        running.tick()
        XCTAssertEqual(tracker.doneTasks.count, 0)
        tracker.toggleDone(id, at: now)
        now += 24 * 3600
        _ = model()
        XCTAssertEqual(tracker.doneTasks.count, 0)
    }

    func testTasksSavedBeforeThisStillLoad() throws {
        let json = #"{"id":"8B1C2E0A-5D0F-4C3E-9C55-0D2A7F1B6E11","title":"Old","isDone":false,"completedFocuses":1}"#
        let task = try JSONDecoder().decode(TaskItem.self, from: Data(json.utf8))
        XCTAssertFalse(task.isDaily)
        let daily = json.replacingOccurrences(of: "}", with: #","repeatsDaily":true}"#)
        XCTAssertEqual(try JSONDecoder().decode(TaskItem.self, from: Data(daily.utf8)).repetition, .everyDay)
    }
}
