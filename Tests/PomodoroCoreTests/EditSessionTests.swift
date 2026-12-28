import XCTest
@testable import PomodoroCore

@MainActor
final class EditSessionTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PomodoroCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var store = TrackerStore(fileURL: folder.appending(path: "tracker.json"))
    private lazy var tracker = Tracker(store: store, timeZone: { [unowned self] in self.zone })
    private var zone = TimeZone(identifier: "Asia/Seoul")!
    private let midnight = Date(timeIntervalSince1970: 1_798_124_400)
    private var now: Date { time(600) }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func time(_ minutesAfterMidnight: Double) -> Date {
        midnight.addingTimeInterval(minutesAfterMidnight * 60)
    }

    private func record(_ phase: SessionPhase, _ minutesAfterMidnight: Double, minutes: Double) {
        tracker.record(PomodoroTimer.Completion(
            phase: phase,
            duration: minutes * 60,
            endedAt: time(minutesAfterMidnight)
        ))
    }

    private func saved(_ index: Int) -> SavedSession {
        SavedSession(session: tracker.data.sessions[index], index: index)
    }

    private func edit(
        _ index: Int,
        task: UUID?? = nil,
        endedAt: Double? = nil,
        minutes: Int? = nil
    ) -> Bool {
        var entry = SessionEntry(of: tracker.data.sessions[index])
        if let task { entry.taskID = task }
        if let endedAt { entry.endedAt = time(endedAt) }
        if let minutes { entry.minutes = minutes }
        return tracker.updateSession(saved(index), to: entry, at: now)
    }

    private func focuses(on day: Date) -> DailyStatistics {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return DailyStatistics(sessions: tracker.data.sessions, day: day, calendar: calendar)
    }

    func testNoteIsKeptOnOneLineAndRemovedWhenEmptied() {
        record(.focus, 60, minutes: 25)
        XCTAssertNil(tracker.data.sessions[0].note)
        let before = tracker.data
        var entry = SessionEntry(of: before.sessions[0])
        entry.note = "  Outline\nand  first draft "
        XCTAssertTrue(tracker.updateSession(saved(0), to: entry, at: now))
        XCTAssertEqual(tracker.data.sessions[0].note, "Outline and first draft")
        XCTAssertEqual(tracker.data.sessions[0].duration, 1500)
        XCTAssertEqual(Tracker(store: store).data, tracker.data)
        XCTAssertTrue(edit(0, minutes: 30))
        XCTAssertEqual(tracker.data.sessions[0].note, "Outline and first draft")
        entry = SessionEntry(of: tracker.data.sessions[0])
        entry.note = " "
        XCTAssertTrue(tracker.updateSession(saved(0), to: entry, at: now))
        XCTAssertNil(tracker.data.sessions[0].note)
        tracker.undoEditedSession()
        XCTAssertEqual(tracker.data.sessions[0].note, "Outline and first draft")
    }

    func testOnlyTheFocusThatJustEndedAsksForANote() throws {
        record(.focus, 60, minutes: 25)
        XCTAssertNil(tracker.focusWithoutNote(endedAt: time(61)))
        let focus = try XCTUnwrap(tracker.focusWithoutNote(endedAt: time(60)))
        XCTAssertEqual(focus, saved(0))
        record(.shortBreak, 65, minutes: 5)
        XCTAssertNil(tracker.focusWithoutNote(endedAt: time(60)))
        XCTAssertNil(tracker.focusWithoutNote(endedAt: time(65)))
        record(.focus, 90, minutes: 25)
        var entry = SessionEntry(of: tracker.data.sessions[2])
        entry.note = "First draft"
        XCTAssertTrue(tracker.updateSession(saved(2), to: entry, at: now))
        XCTAssertNil(tracker.focusWithoutNote(endedAt: time(90)))
    }

    func testMissedSessionKeepsItsNote() {
        let missed = SessionEntry(taskID: nil, endedAt: time(300), minutes: 25, note: "Read chapter 2")
        XCTAssertTrue(tracker.addMissedSession(missed, at: now))
        XCTAssertEqual(tracker.data.sessions.map(\.note), ["Read chapter 2"])
    }

    func testEditMovesTheFocusToAnotherTaskAndUndoBringsItBack() throws {
        let first = try XCTUnwrap(tracker.addTask(titled: "First"))
        let second = try XCTUnwrap(tracker.addTask(titled: "Second"))
        record(.focus, 60, minutes: 25)
        record(.focus, 120, minutes: 25)
        let before = tracker.data
        XCTAssertTrue(edit(0, task: second.id, endedAt: 180, minutes: 40))
        XCTAssertEqual(tracker.data.tasks.map(\.completedFocuses), [1, 1])
        XCTAssertEqual(tracker.data.sessions.map(\.endedAt), [time(120), time(180)])
        XCTAssertEqual(tracker.data.sessions[1], SessionRecord(
            phase: .focus,
            duration: 2400,
            endedAt: time(180),
            taskID: second.id,
            timeZoneIdentifier: "Asia/Seoul"
        ))
        XCTAssertEqual(Tracker(store: store).data, tracker.data)
        record(.shortBreak, 200, minutes: 5)
        tracker.undoEditedSession()
        XCTAssertNil(tracker.editedSession)
        XCTAssertEqual(tracker.data.tasks, before.tasks)
        XCTAssertEqual(Array(tracker.data.sessions.prefix(2)), before.sessions)
        XCTAssertEqual(tracker.data.sessions.count, 3)
        XCTAssertEqual(tracker.data.sessions[0].taskID, first.id)
        XCTAssertEqual(Tracker(store: store).data, tracker.data)
    }

    func testTheSameRulesApplyAsForAMissedSession() {
        record(.focus, 60, minutes: 25)
        let before = tracker.data
        XCTAssertFalse(edit(0, minutes: 0))
        XCTAssertFalse(edit(0, minutes: 181))
        XCTAssertFalse(edit(0, endedAt: 601))
        XCTAssertEqual(tracker.data, before)
        XCTAssertNil(tracker.editedSession)
        XCTAssertTrue(edit(0))
        XCTAssertEqual(tracker.data, before)
        XCTAssertNil(tracker.editedSession)
    }

    func testASessionDoesNotOverlapItself() {
        record(.focus, 60, minutes: 25)
        record(.shortBreak, 65, minutes: 5)
        let entry = SessionEntry(taskID: nil, endedAt: time(62), minutes: 25)
        XCTAssertEqual(tracker.sessions(overlapping: entry).count, 2)
        XCTAssertEqual(tracker.sessions(overlapping: entry, except: saved(0)).map(\.phase), [.shortBreak])
        let unchanged = SessionEntry(of: tracker.data.sessions[0])
        XCTAssertTrue(tracker.sessions(overlapping: unchanged, except: saved(0)).isEmpty)
    }

    func testEditingFindsTheSessionAfterOthersMoved() {
        record(.focus, 60, minutes: 25)
        record(.focus, 120, minutes: 30)
        let target = saved(1)
        tracker.removeSession(at: 0)
        XCTAssertEqual(tracker.index(of: target), 0)
        var entry = SessionEntry(of: target.session)
        entry.minutes = 45
        XCTAssertTrue(tracker.updateSession(target, to: entry, at: now))
        XCTAssertNil(tracker.removedSession)
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [2700])
        tracker.removeSession(at: 0)
        XCTAssertNil(tracker.editedSession)
        XCTAssertNil(tracker.index(of: target))
        XCTAssertFalse(tracker.updateSession(target, to: entry, at: now))
    }

    func testBreaksKeepNoTaskAndDeletedTasksStay() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        record(.focus, 60, minutes: 25)
        record(.shortBreak, 65, minutes: 5)
        tracker.removeTask(task.id)
        XCTAssertTrue(edit(0, minutes: 30))
        XCTAssertEqual(tracker.data.sessions[0].taskID, task.id)
        XCTAssertTrue(edit(0, task: .some(UUID())))
        XCTAssertNil(tracker.data.sessions[0].taskID)
        XCTAssertTrue(edit(1, task: .some(task.id), minutes: 10))
        XCTAssertEqual(tracker.data.sessions[1].phase, .shortBreak)
        XCTAssertNil(tracker.data.sessions[1].taskID)
        XCTAssertEqual(tracker.data.sessions[1].duration, 600)
    }

    func testStatisticsGoalAndCSVFollowTheEditAcrossMidnight() throws {
        let suite = folder.lastPathComponent
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let goal = DailyGoal(defaults: defaults)
        goal.setTarget(1)
        record(.focus, 10, minutes: 25)
        zone = TimeZone(identifier: "America/New_York")!
        XCTAssertEqual(goal.progress(on: focuses(on: now))?.isReached, true)
        XCTAssertTrue(edit(0, endedAt: -1, minutes: 50))
        XCTAssertEqual(goal.progress(on: focuses(on: now))?.isReached, false)
        XCTAssertEqual(focuses(on: time(-60)).focusTime, 3000)
        XCTAssertTrue(SessionCSV.text(from: tracker.data).hasSuffix("\r\n2026-12-24T23:59:00+09:00,Asia/Seoul,Focus,50,,,\r\n"))
        tracker.undoEditedSession()
        XCTAssertEqual(goal.progress(on: focuses(on: now))?.isReached, true)
        XCTAssertTrue(SessionCSV.text(from: tracker.data).hasSuffix("\r\n2026-12-25T00:10:00+09:00,Asia/Seoul,Focus,25,,,\r\n"))
    }

    func testEditedSessionIsInTheBackupAndRestoringEndsTheUndo() throws {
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
        record(.focus, 60, minutes: 25)
        XCTAssertTrue(edit(0, minutes: 45))
        let file = try manager.currentBackup().fileContents()
        XCTAssertTrue(edit(0, minutes: 90))
        try manager.restore(try Backup(fileContents: file))
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [2700])
        XCTAssertNil(tracker.editedSession)
    }
}
