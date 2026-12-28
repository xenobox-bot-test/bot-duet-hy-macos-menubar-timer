import XCTest
@testable import PomodoroCore

@MainActor
final class RemoveSessionTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store, timeZone: { [calendar] in calendar.timeZone })
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }()
    private let start = Date(timeIntervalSince1970: 1_798_156_800)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func record(_ phases: SessionPhase...) {
        for phase in phases {
            let hours = Double(tracker.data.sessions.count)
            tracker.record(PomodoroTimer.Completion(
                phase: phase,
                duration: phase == .focus ? 1500 : 300,
                endedAt: start.addingTimeInterval(hours * 3600)
            ))
        }
    }

    private var today: DailyStatistics {
        DailyStatistics(sessions: tracker.data.sessions, day: start, calendar: calendar)
    }

    func testRemovingAFocusUpdatesStatisticsGoalTasksAndCSV() throws {
        let suite = folder.lastPathComponent
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let goal = DailyGoal(defaults: defaults)
        goal.setTarget(2)
        tracker.addTask(titled: "Write report")
        record(.focus, .shortBreak, .focus)
        XCTAssertEqual(goal.progress(on: today)?.isReached, true)
        let before = SessionCSV.text(from: tracker.data)

        tracker.removeSession(at: 0)

        XCTAssertEqual(today.focusCount, 1)
        XCTAssertEqual(today.focusTime, 1500)
        XCTAssertEqual(goal.progress(on: today), GoalProgress(completed: 1, target: 2))
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1])
        let items = TaskFocus.breakdown(of: tracker.data, days: 1, endingAt: start, calendar: calendar)
        XCTAssertEqual(items.map(\.focusCount), [1])
        XCTAssertEqual(SessionCSV.text(from: tracker.data), [
            "Ended at,Time zone,Type,Minutes,Task,Note,Interruptions",
            "2026-12-25T10:00:00+09:00,Asia/Seoul,Short break,5,,,",
            "2026-12-25T11:00:00+09:00,Asia/Seoul,Focus,25,Write report,,",
            ""
        ].joined(separator: "\r\n"))

        tracker.restoreRemovedSession()

        XCTAssertEqual(goal.progress(on: today)?.isReached, true)
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [2])
        XCTAssertEqual(SessionCSV.text(from: tracker.data), before)
    }

    func testRemovalAndUndoAreSaved() throws {
        record(.focus, .shortBreak)
        let original = tracker.data
        tracker.removeSession(at: 1)
        XCTAssertEqual(try store.load().sessions.map(\.phase), [.focus])
        tracker.restoreRemovedSession()
        XCTAssertEqual(try store.load(), original)
    }

    func testUndoPutsTheSessionBackInPlaceAfterANewOneIsRecorded() {
        record(.focus, .shortBreak, .longBreak)
        tracker.removeSession(at: 1)
        record(.focus)
        tracker.restoreRemovedSession()
        XCTAssertEqual(tracker.data.sessions.map(\.phase), [.focus, .shortBreak, .longBreak, .focus])
    }

    func testOnlyTheLastRemovalCanBeUndoneOnce() {
        record(.focus, .shortBreak, .longBreak)
        tracker.removeSession(at: 2)
        tracker.removeSession(at: 1)
        tracker.restoreRemovedSession()
        XCTAssertNil(tracker.removedSession)
        tracker.restoreRemovedSession()
        XCTAssertEqual(tracker.data.sessions.map(\.phase), [.focus, .shortBreak])
    }

    func testRemovingABreakLeavesTheTaskCountAlone() {
        tracker.addTask(titled: "Write report")
        record(.focus, .shortBreak)
        tracker.removeSession(at: 1)
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1])
    }

    func testUndoAfterTheTaskIsDeletedKeepsTheFocusTime() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        record(.focus)
        tracker.removeSession(at: 0)
        tracker.removeTask(task.id)
        tracker.restoreRemovedSession()
        XCTAssertEqual(today.focusTime, 1500)
        XCTAssertEqual(tracker.data.tasks, [])
    }

    func testRemovingAnUnknownIndexDoesNothing() {
        record(.focus)
        tracker.removeSession(at: 1)
        tracker.removeSession(at: -1)
        XCTAssertEqual(tracker.data.sessions.count, 1)
        XCTAssertNil(tracker.removedSession)
    }
}
