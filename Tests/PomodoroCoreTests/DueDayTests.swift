import XCTest
@testable import PomodoroCore

@MainActor
final class DueDayTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "DueDayTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = launch()
    private let today = DueDay(year: 2026, month: 12, day: 30)
    private let english = Locale(identifier: "en_US")

    private func launch() -> Tracker {
        Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func short(_ day: DueDay) -> String { day.shortText(today: today, locale: english) }
    private func full(_ day: DueDay) -> String { day.fullText(today: today, locale: english) }

    func testTheDayIsTheOneOnTheWallWhereTheUserIs() throws {
        let lateEvening = try Date("2026-12-30T16:30:00Z", strategy: .iso8601)
        XCTAssertEqual(DueDay(lateEvening, timeZone: try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))), today.adding(days: 1))
        XCTAssertEqual(DueDay(lateEvening, timeZone: try XCTUnwrap(TimeZone(identifier: "Europe/London"))), today)
    }

    func testDaysAreCountedAcrossTheYear() {
        XCTAssertEqual(today.adding(days: 2), DueDay(year: 2027, month: 1, day: 1))
        XCTAssertEqual(today.adding(days: -30), DueDay(year: 2026, month: 11, day: 30))
        XCTAssertTrue(today.isBefore(DueDay(year: 2027, month: 1, day: 1)))
        XCTAssertFalse(today.isBefore(today))
    }

    func testTextSaysHowCloseTheDayIs() {
        XCTAssertEqual([-1, 0, 1, 2].map { short(today.adding(days: $0)) }, ["Overdue", "Today", "Tomorrow", "Jan 1"])
        XCTAssertEqual(
            [-1, 0, 1, 2].map { full(today.adding(days: $0)) },
            ["Was due Tue, Dec 29", "Due today", "Due tomorrow", "Due Fri, Jan 1"]
        )
    }

    func testChoicesAreAWeekAndThenWholeWeeks() {
        let choices = DueDay.choices(from: today, keeping: nil)
        XCTAssertEqual(choices.count, 11)
        XCTAssertEqual(choices.first, today)
        XCTAssertEqual(choices.last, today.adding(days: 28))
        XCTAssertEqual(DueDay.choices(from: today, keeping: today), choices)
    }

    func testChoicesKeepADayThatIsNotOffered() {
        let past = today.adding(days: -3)
        let between = today.adding(days: 10)
        XCTAssertEqual(DueDay.choices(from: today, keeping: past).first, past)
        XCTAssertEqual(DueDay.choices(from: today, keeping: between)[8], between)
    }

    func testDueDayIsSavedAndRemoved() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.setDueDay(today, for: id)
        XCTAssertEqual(launch().data.tasks.map(\.dueDay), [today])
        tracker.toggleDone(id)
        tracker.toggleDone(id)
        XCTAssertEqual(tracker.data.tasks[0].dueDay, today)
        tracker.setDueDay(nil, for: id)
        XCTAssertNil(launch().data.tasks[0].dueDay)
    }

    func testOnlyOpenTasksDueByTheDayAreListed() throws {
        let days: [DueDay?] = [today.adding(days: 1), today, nil, today.adding(days: -2), today]
        let ids = try days.enumerated().map { index, day in
            let id = try XCTUnwrap(tracker.addTask(titled: "Task \(index)")).id
            tracker.setDueDay(day, for: id)
            return id
        }
        tracker.toggleDone(ids[4])
        XCTAssertEqual(tracker.tasksDue(by: today).map(\.id), [ids[1], ids[3]])
    }

    func testOverdueTasksMoveToTodayAndBack() throws {
        let days: [DueDay?] = [today.adding(days: -2), today, nil, today.adding(days: -1), today.adding(days: -5)]
        let ids = try days.enumerated().map { index, day in
            let id = try XCTUnwrap(tracker.addTask(titled: "Task \(index)")).id
            tracker.setDueDay(day, for: id)
            return id
        }
        tracker.toggleDone(ids[4])
        tracker.moveOverdueTasks(to: today)
        XCTAssertEqual(launch().data.tasks.map(\.dueDay), [today, today, nil, today, days[4]])
        XCTAssertEqual(tracker.movedDueTasks.map(\.id), [ids[0], ids[3]])
        XCTAssertEqual(tracker.overdueTasks(on: today), [])
        tracker.setDueDay(today.adding(days: 3), for: ids[3])
        XCTAssertEqual(tracker.movedDueTasks.map(\.id), [ids[0]])
        tracker.undoDueMove()
        XCTAssertEqual(launch().data.tasks.map(\.dueDay), [days[0], today, nil, today.adding(days: 3), days[4]])
        XCTAssertEqual(tracker.movedDueTasks, [])
    }

    func testOpenTasksAreSortedByDueDayAndBack() throws {
        let days: [DueDay?] = [nil, today.adding(days: 3), today, nil, today, today.adding(days: -1)]
        let ids = try days.enumerated().map { index, day in
            let id = try XCTUnwrap(tracker.addTask(titled: "Task \(index)")).id
            tracker.setDueDay(day, for: id)
            return id
        }
        tracker.toggleDone(ids[2])
        tracker.sortByDueDay()
        XCTAssertEqual(launch().data.tasks.map(\.id), [5, 4, 2, 1, 0, 3].map { ids[$0] })
        XCTAssertTrue(tracker.isSortedByDueDay)
        tracker.undoSorting()
        XCTAssertEqual(launch().data.tasks.map(\.id), ids)
        XCTAssertFalse(tracker.isSortedByDueDay)
        tracker.sortByDueDay()
        tracker.moveTask(ids[3], by: -1)
        XCTAssertFalse(tracker.isSortedByDueDay)
        let moved = tracker.data.tasks
        tracker.undoSorting()
        XCTAssertEqual(tracker.data.tasks, moved)
    }

    func testSortingSortedTasksOffersNoUndo() throws {
        for title in ["Write report", "Read book"] { tracker.addTask(titled: title) }
        tracker.sortByDueDay()
        XCTAssertFalse(tracker.isSortedByDueDay)
    }

    func testADailyTaskHasNoDueDay() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Read mail")).id
        tracker.setDueDay(today, for: id)
        tracker.setRepetition(.everyDay, for: id)
        XCTAssertNil(tracker.data.tasks[0].dueDay)
        tracker.setDueDay(today, for: id)
        XCTAssertNil(tracker.data.tasks[0].dueDay)
    }

    func testTasksSavedBeforeThisStillLoad() throws {
        let json = #"{"id":"8B1C2E0A-5D0F-4C3E-9C55-0D2A7F1B6E11","title":"Old","isDone":false,"completedFocuses":1}"#
        XCTAssertNil(try JSONDecoder().decode(TaskItem.self, from: Data(json.utf8)).dueDay)
    }
}
