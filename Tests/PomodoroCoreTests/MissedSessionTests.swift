import XCTest
@testable import PomodoroCore

@MainActor
final class MissedSessionTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store, timeZone: { [unowned self] in self.zone })
    private var zone = TimeZone(identifier: "Asia/Seoul")!
    private let midnight = Date(timeIntervalSince1970: 1_798_124_400)
    private var now: Date { midnight.addingTimeInterval(10 * 3600) }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func missed(_ minutesAfterMidnight: Double, length: Int = 25, task: UUID? = nil) -> SessionEntry {
        SessionEntry(taskID: task, endedAt: midnight.addingTimeInterval(minutesAfterMidnight * 60), minutes: length)
    }

    private func record(_ phase: SessionPhase, _ minutesAfterMidnight: Double, minutes: Double) {
        tracker.record(PomodoroTimer.Completion(
            phase: phase,
            duration: minutes * 60,
            endedAt: midnight.addingTimeInterval(minutesAfterMidnight * 60)
        ))
    }

    private func statistics(_ day: Date, in zone: String = "Asia/Seoul") -> DailyStatistics {
        DailyStatistics(sessions: tracker.data.sessions, day: day, calendar: calendar(zone))
    }

    func testFutureEndsAndLengthsOutOfRangeAreRefused() {
        XCTAssertEqual(missed(60, length: 0).problem(at: now), .length)
        XCTAssertEqual(missed(60, length: -5).problem(at: now), .length)
        XCTAssertEqual(missed(60, length: 181).problem(at: now), .length)
        XCTAssertNil(missed(60, length: 1).problem(at: now))
        XCTAssertNil(missed(200, length: 180).problem(at: now))
        XCTAssertNil(missed(600).problem(at: now))
        XCTAssertEqual(missed(601).problem(at: now), .endsInTheFuture)
        XCTAssertFalse(tracker.addMissedSession(missed(60, length: 0), at: now))
        XCTAssertFalse(tracker.addMissedSession(missed(601), at: now))
        XCTAssertTrue(tracker.data.sessions.isEmpty)
        XCTAssertNil(tracker.addedSession)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.fileURL.path))
    }

    func testOverlapStartsAndEndsWithTheSession() {
        let saved = SessionRecord(phase: .shortBreak, duration: 600, endedAt: midnight.addingTimeInterval(3600))
        XCTAssertFalse(missed(50).overlaps(saved))
        XCTAssertTrue(missed(51).overlaps(saved))
        XCTAssertTrue(missed(58, length: 3).overlaps(saved))
        XCTAssertTrue(missed(120, length: 100).overlaps(saved))
        XCTAssertTrue(missed(84).overlaps(saved))
        XCTAssertFalse(missed(85).overlaps(saved))
    }

    func testAddedSessionIsSavedInOrderWithItsTask() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        record(.focus, 60, minutes: 25)
        record(.focus, 180, minutes: 25)
        XCTAssertTrue(tracker.addMissedSession(missed(120, length: 40, task: task.id), at: now))
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [1500, 2400, 1500])
        XCTAssertEqual(tracker.data.sessions[1], SessionRecord(
            phase: .focus,
            duration: 2400,
            endedAt: midnight.addingTimeInterval(7200),
            taskID: task.id,
            timeZoneIdentifier: "Asia/Seoul"
        ))
        XCTAssertEqual(tracker.data.tasks[0].completedFocuses, 3)
        XCTAssertTrue(tracker.addMissedSession(missed(10), at: now))
        XCTAssertEqual(tracker.data.sessions[0].endedAt, midnight.addingTimeInterval(600))
        XCTAssertEqual(Tracker(store: store).data, tracker.data)
    }

    func testUndoTakesBackOnlyTheAddedSession() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        record(.focus, 60, minutes: 25)
        let before = tracker.data
        tracker.addMissedSession(missed(30, task: task.id), at: now)
        record(.shortBreak, 200, minutes: 5)
        tracker.undoAddedSession()
        XCTAssertNil(tracker.addedSession)
        XCTAssertNil(tracker.removedSession)
        XCTAssertEqual(tracker.data.tasks, before.tasks)
        XCTAssertEqual(tracker.data.sessions.map(\.phase), [.focus, .shortBreak])
        XCTAssertEqual(Tracker(store: store).data, tracker.data)
        tracker.undoAddedSession()
        XCTAssertEqual(tracker.data.sessions.count, 2)
    }

    func testOnlyTheLastChangeCanBeUndone() {
        record(.focus, 60, minutes: 25)
        record(.focus, 120, minutes: 25)
        tracker.removeSession(at: 0)
        tracker.addMissedSession(missed(30), at: now)
        XCTAssertNil(tracker.removedSession)
        tracker.removeSession(at: 0)
        XCTAssertNil(tracker.addedSession)
        tracker.restoreRemovedSession()
        XCTAssertEqual(tracker.data.sessions.map(\.endedAt), [30, 120].map { midnight.addingTimeInterval($0 * 60) })
        tracker.addMissedSession(missed(40), at: now)
        tracker.replaceData(with: TrackerData(), keepsFocusTask: false)
        XCTAssertNil(tracker.addedSession)
    }

    func testSessionOfADeletedTaskHasNoTask() {
        XCTAssertTrue(tracker.addMissedSession(missed(60, task: UUID()), at: now))
        XCTAssertNil(tracker.data.sessions[0].taskID)
    }

    func testSessionCountsOnTheDayItEnded() throws {
        let suite = folder.lastPathComponent
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let goal = DailyGoal(defaults: defaults)
        goal.setTarget(1)
        let yesterday = midnight.addingTimeInterval(-3600)
        tracker.addMissedSession(missed(-1), at: now)
        XCTAssertEqual(statistics(yesterday).focusCount, 1)
        XCTAssertEqual(statistics(now).focusCount, 0)
        XCTAssertEqual(goal.progress(on: statistics(now))?.isReached, false)
        tracker.addMissedSession(missed(0), at: now)
        XCTAssertEqual(statistics(yesterday).focusCount, 1)
        XCTAssertEqual(statistics(now).focusCount, 1)
        XCTAssertEqual(statistics(now).focusTime, 1500)
        XCTAssertEqual(goal.progress(on: statistics(now))?.isReached, true)
        tracker.undoAddedSession()
        XCTAssertEqual(goal.progress(on: statistics(now))?.isReached, false)
    }

    func testSessionKeepsTheTimeZoneItWasAddedIn() {
        tracker.addMissedSession(missed(5), at: now)
        zone = TimeZone(identifier: "America/New_York")!
        tracker.addMissedSession(missed(65), at: now)
        XCTAssertEqual(tracker.data.sessions.map(\.timeZoneIdentifier), ["Asia/Seoul", "America/New_York"])
        XCTAssertEqual(SessionCSV.text(from: tracker.data).components(separatedBy: "\r\n").dropFirst().dropLast(), [
            "2026-12-25T00:05:00+09:00,Asia/Seoul,Focus,25,,,",
            "2026-12-24T11:05:00-05:00,America/New_York,Focus,25,,,"
        ])
        let christmasInNewYork = midnight.addingTimeInterval(20 * 3600)
        XCTAssertEqual(statistics(christmasInNewYork, in: "America/New_York").focusCount, 1)
        XCTAssertEqual(statistics(midnight, in: "America/New_York").focusCount, 1)
    }

    func testAddedSessionIsInTheBackup() throws {
        let suite = folder.lastPathComponent
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let manager = BackupManager(
            controller: TimerController(),
            tracker: tracker,
            configurationStore: ConfigurationStore(defaults: defaults),
            goal: DailyGoal(defaults: defaults),
            preferences: AppPreferences(defaults: defaults),
            folder: folder
        )
        tracker.addTask(titled: "Write report")
        tracker.addMissedSession(missed(60, task: tracker.data.tasks[0].id), at: now)
        let saved = tracker.data
        let file = try manager.currentBackup().fileContents()
        tracker.undoAddedSession()
        XCTAssertNotEqual(tracker.data, saved)
        try manager.restore(try Backup(fileContents: file))
        XCTAssertEqual(tracker.data.sessions, saved.sessions)
        XCTAssertEqual(tracker.data.tasks, saved.tasks)
    }
}
