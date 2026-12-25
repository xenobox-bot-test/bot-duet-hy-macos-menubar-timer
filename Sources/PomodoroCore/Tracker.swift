import Foundation
import Observation

@MainActor
@Observable
public final class Tracker {
    public private(set) var data: TrackerData
    public private(set) var storageError: String?
    public private(set) var unreadableFileCopy: URL?
    public private(set) var removedSession: RemovedSession?
    public private(set) var addedSession: AddedSession?

    @ObservationIgnored private var unreadableFileInPlace = false
    @ObservationIgnored private var lastRetry = Date.distantPast
    @ObservationIgnored private let store: TrackerStore
    @ObservationIgnored private let timeZone: () -> TimeZone

    public init(store: TrackerStore, timeZone: @escaping () -> TimeZone = { .autoupdatingCurrent }) {
        self.store = store
        self.timeZone = timeZone
        do {
            data = try store.load()
        } catch {
            data = TrackerData()
            unreadableFileInPlace = true
            attempt(setAsideUnreadableFile)
        }
    }

    public var activeTask: TaskItem? {
        data.tasks.first { $0.id == data.activeTaskID }
    }

    public var openTasks: [TaskItem] {
        data.tasks.filter { !$0.isDone }
    }

    public var doneTasks: [TaskItem] {
        data.tasks.filter(\.isDone)
    }

    @discardableResult
    public func addTask(titled title: String) -> TaskItem? {
        guard let title = Self.cleaned(title) else { return nil }
        let task = TaskItem(title: title)
        data.tasks.append(task)
        if data.activeTaskID == nil { setActiveTask(task.id) }
        save()
        return task
    }

    @discardableResult
    public func renameTask(_ id: UUID, to title: String) -> Bool {
        guard
            let title = Self.cleaned(title),
            let index = data.tasks.firstIndex(where: { $0.id == id })
        else { return false }
        data.tasks[index].title = title
        save()
        return true
    }

    public func setEstimate(_ focuses: Int, for id: UUID) {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        let range = TaskItem.estimateRange
        let estimate = min(max(focuses, range.lowerBound), range.upperBound)
        data.tasks[index].estimatedFocuses = estimate == 0 ? nil : estimate
        save()
    }

    public func selectTask(_ id: UUID) {
        guard let task = data.tasks.first(where: { $0.id == id }), !task.isDone else { return }
        setActiveTask(data.activeTaskID == id ? nil : id)
        save()
    }

    public func toggleDone(_ id: UUID) {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        data.tasks[index].isDone.toggle()
        if data.tasks[index].isDone, data.activeTaskID == id { data.activeTaskID = nil }
        save()
    }

    public func canMoveTask(_ id: UUID, by offset: Int) -> Bool {
        destination(of: id, movedBy: offset) != nil
    }

    public func moveTask(_ id: UUID, by offset: Int) {
        guard let (index, target) = destination(of: id, movedBy: offset) else { return }
        let task = data.tasks.remove(at: index)
        data.tasks.insert(task, at: target)
        save()
    }

    private func destination(of id: UUID, movedBy offset: Int) -> (index: Int, target: Int)? {
        guard
            offset != 0,
            let index = data.tasks.firstIndex(where: { $0.id == id })
        else { return nil }
        let group = data.tasks.indices.filter { data.tasks[$0].isDone == data.tasks[index].isDone }
        guard
            let position = group.firstIndex(of: index),
            group.indices.contains(position + offset)
        else { return nil }
        return (index, group[position + offset])
    }

    public func removeTask(_ id: UUID) {
        data.tasks.removeAll { $0.id == id }
        if data.focusTaskID == id { data.focusTaskID = nil }
        if data.activeTaskID == id { data.activeTaskID = nil }
        save()
    }

    public func beginFocus() {
        guard data.focusTaskID != data.activeTaskID else { return }
        data.focusTaskID = data.activeTaskID
        save()
    }

    public func record(_ completion: PomodoroTimer.Completion) {
        let taskID = completion.phase == .focus ? data.focusTaskID : nil
        let session = SessionRecord(
            phase: completion.phase,
            duration: completion.duration,
            endedAt: completion.endedAt,
            taskID: taskID,
            timeZoneIdentifier: timeZone().identifier
        )
        data.sessions.append(session)
        addCompletedFocuses(1, for: session)
        save()
    }

    public func removeSession(at index: Int) {
        guard data.sessions.indices.contains(index) else { return }
        let session = data.sessions.remove(at: index)
        removedSession = RemovedSession(session: session, index: index)
        addedSession = nil
        addCompletedFocuses(-1, for: session)
        save()
    }

    public func restoreRemovedSession() {
        guard let removed = removedSession else { return }
        removedSession = nil
        data.sessions.insert(removed.session, at: min(removed.index, data.sessions.count))
        addCompletedFocuses(1, for: removed.session)
        save()
    }

    @discardableResult
    public func addMissedSession(_ missed: MissedSession, at now: Date) -> Bool {
        guard missed.problem(at: now) == nil else { return false }
        let session = SessionRecord(
            phase: .focus,
            duration: missed.duration,
            endedAt: missed.endedAt,
            taskID: data.tasks.contains { $0.id == missed.taskID } ? missed.taskID : nil,
            timeZoneIdentifier: timeZone().identifier
        )
        let index = data.sessions.lastIndex { $0.endedAt <= session.endedAt }.map { $0 + 1 } ?? 0
        data.sessions.insert(session, at: index)
        addedSession = AddedSession(session: session, index: index)
        removedSession = nil
        addCompletedFocuses(1, for: session)
        save()
        return true
    }

    public func undoAddedSession() {
        guard let added = addedSession else { return }
        addedSession = nil
        guard
            data.sessions.indices.contains(added.index),
            data.sessions[added.index] == added.session
        else { return }
        data.sessions.remove(at: added.index)
        addCompletedFocuses(-1, for: added.session)
        save()
    }

    public func replaceData(with newData: TrackerData, keepsFocusTask: Bool) {
        let focusTaskID = keepsFocusTask ? data.focusTaskID : newData.activeTaskID
        data = newData
        if activeTask?.isDone ?? true { data.activeTaskID = nil }
        data.focusTaskID = data.tasks.contains { $0.id == focusTaskID } ? focusTaskID : nil
        removedSession = nil
        addedSession = nil
        save()
    }

    public func dismissUnreadableFileNotice() {
        unreadableFileCopy = nil
    }

    public func retryFailedSave(at now: Date) {
        guard storageError != nil, abs(now.timeIntervalSince(lastRetry)) >= 30 else { return }
        lastRetry = now
        save()
    }

    public func saveBeforeQuitting() {
        if storageError != nil { save() }
    }

    private func addCompletedFocuses(_ change: Int, for session: SessionRecord) {
        guard
            session.phase == .focus,
            let index = data.tasks.firstIndex(where: { $0.id == session.taskID })
        else { return }
        data.tasks[index].completedFocuses = max(0, data.tasks[index].completedFocuses + change)
    }

    private func setActiveTask(_ id: UUID?) {
        data.activeTaskID = id
        data.focusTaskID = id
    }

    private static func cleaned(_ title: String) -> String? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func save() {
        attempt {
            try setAsideUnreadableFile()
            try store.save(data)
        }
    }

    private func setAsideUnreadableFile() throws {
        guard unreadableFileInPlace else { return }
        unreadableFileCopy = try store.setAsideUnreadableFile()
        unreadableFileInPlace = false
    }

    private func attempt(_ work: () throws -> Void) {
        do {
            try work()
            storageError = nil
        } catch {
            storageError = error.localizedDescription
        }
    }
}
