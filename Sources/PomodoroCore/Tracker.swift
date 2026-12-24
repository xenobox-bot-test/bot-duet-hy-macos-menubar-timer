import Foundation
import Observation

@MainActor
@Observable
public final class Tracker {
    public private(set) var data: TrackerData
    public private(set) var storageError: String?

    @ObservationIgnored private let store: TrackerStore

    public init(store: TrackerStore) {
        self.store = store
        do {
            data = try store.load()
        } catch {
            data = TrackerData()
            storageError = error.localizedDescription
            try? store.setAsideUnreadableFile()
        }
    }

    public var activeTask: TaskItem? {
        data.tasks.first { $0.id == data.activeTaskID }
    }

    @discardableResult
    public func addTask(titled title: String) -> TaskItem? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let task = TaskItem(title: trimmed)
        data.tasks.append(task)
        if data.activeTaskID == nil { data.activeTaskID = task.id }
        save()
        return task
    }

    public func selectTask(_ id: UUID) {
        guard let task = data.tasks.first(where: { $0.id == id }), !task.isDone else { return }
        data.activeTaskID = data.activeTaskID == id ? nil : id
        save()
    }

    public func toggleDone(_ id: UUID) {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        data.tasks[index].isDone.toggle()
        if data.tasks[index].isDone, data.activeTaskID == id { data.activeTaskID = nil }
        save()
    }

    public func removeTask(_ id: UUID) {
        data.tasks.removeAll { $0.id == id }
        if data.activeTaskID == id { data.activeTaskID = nil }
        save()
    }

    public func record(_ completion: PomodoroTimer.Completion) {
        let taskID = completion.phase == .focus ? data.activeTaskID : nil
        data.sessions.append(
            SessionRecord(
                phase: completion.phase,
                duration: completion.duration,
                endedAt: completion.endedAt,
                taskID: taskID
            )
        )
        if let index = data.tasks.firstIndex(where: { $0.id == taskID }) {
            data.tasks[index].completedFocuses += 1
        }
        save()
    }

    private func save() {
        do {
            try store.save(data)
            storageError = nil
        } catch {
            storageError = error.localizedDescription
        }
    }
}
