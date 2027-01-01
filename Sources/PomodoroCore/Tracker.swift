import Foundation
import Observation

@MainActor
@Observable
public final class Tracker {
    static let mostInterruptions = 99

    public private(set) var data: TrackerData
    public private(set) var storageError: String?
    public private(set) var unreadableFileCopy: URL?
    public private(set) var addedTasks: Set<UUID> = []
    public private(set) var removedTasks: [RemovedTask] = []
    public private(set) var removedSession: RemovedSession?
    public private(set) var addedSession: AddedSession?
    public private(set) var editedSession: EditedSession?
    public private(set) var unfinishedFocus: SessionEntry?

    private struct Finish {
        let taskID: UUID
        let wasActive: Bool
        let nextActiveID: UUID?
    }

    private var lastFinish: Finish?

    private struct DueMove {
        let day: DueDay
        let previousDays: [UUID: DueDay]
    }

    private var lastDueMove: DueMove?

    private struct Sorting {
        let before: [UUID]
        let after: [UUID]
    }

    private var lastSorting: Sorting?

    private enum Change {
        case tasks
        case finish
        case dueMove
        case sorting
        case session
    }

    @ObservationIgnored private var changes: [Change] = []

    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored var onFocusTaskChange: ((_ old: UUID?, _ new: UUID?) -> Void)?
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
    public func addTask(titled title: String, today: DueDay? = nil) -> TaskItem? {
        guard let task = TypedTask(title, today: today ?? currentDay)?.item else { return nil }
        data.tasks.append(task)
        if data.activeTaskID == nil { setActiveTask(task.id) }
        save()
        return task
    }

    public func addTasks(titled titles: [String], today: DueDay? = nil) {
        addTasks(titles.map { TaskLines.Line(title: $0) }, today: today)
    }

    public func addTasks(_ lines: [TaskLines.Line], today: DueDay? = nil) {
        let today = today ?? currentDay
        let tasks = lines.compactMap { line -> TaskItem? in
            var task = TypedTask(line.title, today: today)?.item
            task?.note = line.note
            return task
        }
        guard let first = tasks.first else { return }
        data.tasks += tasks
        if data.activeTaskID == nil { setActiveTask(first.id) }
        forgetTaskChange()
        addedTasks = Set(tasks.map(\.id))
        remember(.tasks)
        save()
    }

    @discardableResult
    public func addAgain(_ id: UUID) -> TaskItem? {
        guard let old = data.tasks.first(where: { $0.id == id }), old.isDone, !old.isDaily else { return nil }
        var task = TaskItem(title: old.title, estimatedFocuses: old.estimatedFocuses, focusMinutes: old.focusMinutes)
        task.note = old.note.map(TaskNote.reopening)
        data.tasks.append(task)
        if data.activeTaskID == nil { setActiveTask(task.id) }
        forgetTaskChange()
        addedTasks = [task.id]
        remember(.tasks)
        save()
        return task
    }

    public func takeBackAddedTasks() {
        let added = addedTasks
        guard !added.isEmpty else { return }
        removeTasks { added.contains($0.id) }
        forgetTaskChange()
        changes.removeAll { $0 == .tasks }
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

    public func setNote(_ note: String, for id: UUID) {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        let note = Self.cleaned(note)
        guard data.tasks[index].note != note else { return }
        data.tasks[index].note = note
        save()
    }

    public func toggleStep(_ step: TaskNote.Step.ID, for id: UUID) {
        guard let note = data.tasks.first(where: { $0.id == id })?.note else { return }
        setNote(TaskNote.toggling(step, in: note), for: id)
    }

    public func finishNextStep() {
        guard let task = activeTask, !task.isDone, let step = task.nextStep else { return }
        toggleStep(step.id, for: task.id)
    }

    public func addSteps(_ text: String, to id: UUID) {
        guard
            let task = data.tasks.first(where: { $0.id == id }),
            let note = TaskNote.adding(text, to: task.note)
        else { return }
        setNote(note, for: id)
    }

    public func setEstimate(_ focuses: Int, for id: UUID) {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        let range = TaskItem.estimateRange
        let estimate = min(max(focuses, range.lowerBound), range.upperBound)
        data.tasks[index].estimatedFocuses = estimate == 0 ? nil : estimate
        save()
    }

    public func setFocusMinutes(_ minutes: Int?, for id: UUID) {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        let range = SessionEntry.minutesRange
        data.tasks[index].focusMinutes = minutes.map { min(max($0, range.lowerBound), range.upperBound) }
        save()
    }

    public func setRepetition(_ repetition: TaskRepetition?, for id: UUID) {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        data.tasks[index].repetition = repetition
        if repetition != nil { data.tasks[index].dueDay = nil }
        save()
    }

    public func setDueDay(_ day: DueDay?, for id: UUID) {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }), !data.tasks[index].isDaily else { return }
        data.tasks[index].dueDay = day
        save()
    }

    public func reopenDailyTasks(at now: Date, calendar: Calendar = .autoupdatingCurrent) {
        let due = data.tasks.indices.filter { index in
            let task = data.tasks[index]
            guard task.isDone, let start = task.repetition?.lastStart(before: now, calendar: calendar) else { return false }
            return task.doneAt.map { $0 < start } ?? true
        }
        guard !due.isEmpty else { return }
        for index in due {
            data.tasks[index].isDone = false
            data.tasks[index].doneAt = nil
            data.tasks[index].note = data.tasks[index].note.map(TaskNote.reopening)
            data.tasks[index].completedFocuses = 0
        }
        save()
    }

    public func tasksDue(by day: DueDay) -> [TaskItem] {
        openTasks.filter { task in
            guard let dueDay = task.dueDay else { return false }
            return dueDay == day || dueDay.isBefore(day)
        }
    }

    public func overdueTasks(on day: DueDay) -> [TaskItem] {
        openTasks.filter { $0.dueDay?.isBefore(day) ?? false }
    }

    public func moveOverdueTasks(to day: DueDay) {
        let overdue = overdueTasks(on: day)
        guard !overdue.isEmpty else { return }
        let previousDays = overdue.reduce(into: [UUID: DueDay]()) { $0[$1.id] = $1.dueDay }
        for index in data.tasks.indices where previousDays[data.tasks[index].id] != nil {
            data.tasks[index].dueDay = day
        }
        lastDueMove = DueMove(day: day, previousDays: previousDays)
        remember(.dueMove)
        save()
    }

    public var movedDueTasks: [TaskItem] {
        guard let lastDueMove else { return [] }
        return data.tasks.filter { lastDueMove.previousDays[$0.id] != nil && $0.dueDay == lastDueMove.day }
    }

    public func undoDueMove() {
        guard let move = lastDueMove else { return }
        for index in data.tasks.indices where data.tasks[index].dueDay == move.day {
            if let previous = move.previousDays[data.tasks[index].id] { data.tasks[index].dueDay = previous }
        }
        forgetDueMove()
        save()
    }

    public func forgetDueMove() {
        lastDueMove = nil
    }

    public var isSortedByDueDay: Bool {
        guard let lastSorting else { return false }
        return data.tasks.map(\.id) == lastSorting.after
    }

    public func sortByDueDay() {
        let before = data.tasks.map(\.id)
        let places = data.tasks.indices.filter { !data.tasks[$0].isDone }
        let sorted = places.map { data.tasks[$0] }.enumerated().sorted { first, second in
            switch (first.element.dueDay, second.element.dueDay) {
            case let (day?, other?) where day != other: return day.isBefore(other)
            case (_?, nil): return true
            case (nil, _?): return false
            default: return first.offset < second.offset
            }
        }
        for (place, task) in zip(places, sorted) { data.tasks[place] = task.element }
        let after = data.tasks.map(\.id)
        guard after != before else { return }
        lastSorting = Sorting(before: before, after: after)
        remember(.sorting)
        save()
    }

    public func undoSorting() {
        guard isSortedByDueDay, let lastSorting else { return }
        let tasks = Dictionary(uniqueKeysWithValues: data.tasks.map { ($0.id, $0) })
        data.tasks = lastSorting.before.compactMap { tasks[$0] }
        forgetSorting()
        save()
    }

    public func forgetSorting() {
        lastSorting = nil
    }

    public func selectTask(_ id: UUID) {
        guard let task = data.tasks.first(where: { $0.id == id }), !task.isDone else { return }
        setActiveTask(data.activeTaskID == id ? nil : id)
        save()
    }

    public func startFocus(on id: UUID, with controller: TimerController) {
        guard let task = data.tasks.first(where: { $0.id == id }), !task.isDone else { return }
        controller.refresh()
        if data.activeTaskID != id {
            setActiveTask(id)
            save()
        }
        controller.startFocus()
    }

    public func tasksDone(on day: Date, calendar: Calendar = .autoupdatingCurrent) -> Int {
        doneTasks.filter { task in task.doneAt.map { calendar.isDate($0, inSameDayAs: day) } ?? false }.count
    }

    public func toggleDone(_ id: UUID, at now: Date = Date()) {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        data.tasks[index].isDone.toggle()
        data.tasks[index].doneAt = data.tasks[index].isDone ? now : nil
        forgetFinish()
        if data.tasks[index].isDone {
            let wasActive = data.activeTaskID == id
            if wasActive { data.activeTaskID = openTask(after: index)?.id }
            lastFinish = Finish(taskID: id, wasActive: wasActive, nextActiveID: data.activeTaskID)
            remember(.finish)
        }
        save()
    }

    public var finishedTask: TaskItem? {
        guard let lastFinish else { return nil }
        return data.tasks.first { $0.id == lastFinish.taskID && $0.isDone }
    }

    public func forgetFinish() {
        lastFinish = nil
    }

    public func undoFinish() {
        guard
            let finish = lastFinish,
            let index = data.tasks.firstIndex(where: { $0.id == finish.taskID && $0.isDone })
        else { return }
        data.tasks[index].isDone = false
        data.tasks[index].doneAt = nil
        if finish.wasActive, data.activeTaskID == finish.nextActiveID { data.activeTaskID = finish.taskID }
        forgetFinish()
        save()
    }

    private func openTask(after index: Int) -> TaskItem? {
        data.tasks[index...].first { !$0.isDone } ?? openTasks.first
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

    @discardableResult
    public func moveTask(_ id: UUID, toPlaceOf other: UUID) -> Bool {
        guard
            id != other,
            let task = data.tasks.first(where: { $0.id == id }),
            let target = data.tasks.first(where: { $0.id == other }),
            task.isDone == target.isDone
        else { return false }
        let group = data.tasks.filter { $0.isDone == task.isDone }.map(\.id)
        guard let from = group.firstIndex(of: id), let to = group.firstIndex(of: other) else { return false }
        moveTask(id, by: to - from)
        return true
    }

    public func moveTaskToTop(_ id: UUID) {
        guard
            let task = data.tasks.first(where: { $0.id == id }),
            let top = data.tasks.first(where: { $0.isDone == task.isDone })
        else { return }
        moveTask(id, toPlaceOf: top.id)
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
        removeTasks { $0.id == id }
    }

    public func doneTasks(before day: DueDay, timeZone: TimeZone = .autoupdatingCurrent) -> [TaskItem] {
        doneTasks.filter { task in
            !task.isDaily && task.doneAt.map { DueDay($0, timeZone: timeZone).isBefore(day) } ?? true
        }
    }

    public func removeDoneTasks(before day: DueDay, timeZone: TimeZone = .autoupdatingCurrent) {
        let ids = Set(doneTasks(before: day, timeZone: timeZone).map(\.id))
        removeTasks { ids.contains($0.id) }
    }

    public func removeDoneTasks() {
        removeTasks { $0.isDone && !$0.isDaily }
    }

    private func removeTasks(where isRemoved: (TaskItem) -> Bool) {
        let removed = data.tasks.enumerated().filter { isRemoved($0.element) }.map { index, task in
            RemovedTask(
                task: task,
                index: index,
                wasActive: data.activeTaskID == task.id,
                wasInFocus: data.focusTaskID == task.id
            )
        }
        guard !removed.isEmpty else { return }
        forgetTaskChange()
        removedTasks = removed
        remember(.tasks)
        data.tasks.removeAll(where: isRemoved)
        if removed.contains(where: \.wasInFocus) { data.focusTaskID = nil }
        if removed.contains(where: \.wasActive) { data.activeTaskID = nil }
        save()
    }

    public func restoreRemovedTasks() {
        guard !removedTasks.isEmpty else { return }
        for removed in removedTasks {
            data.tasks.insert(removed.task, at: min(removed.index, data.tasks.count))
            if removed.wasActive, data.activeTaskID == nil { data.activeTaskID = removed.task.id }
            if removed.wasInFocus, data.focusTaskID == nil { data.focusTaskID = removed.task.id }
        }
        removedTasks = []
        save()
    }

    public func forgetTaskChange() {
        addedTasks = []
        removedTasks = []
        forgetFinish()
        forgetDueMove()
        forgetSorting()
    }

    private func remember(_ change: Change) {
        changes.removeAll { $0 == change }
        changes.append(change)
    }

    public func undoLastChange() {
        while let change = changes.popLast() {
            if undo(change) { return }
        }
    }

    private func undo(_ change: Change) -> Bool {
        switch change {
        case .tasks where !addedTasks.isEmpty: takeBackAddedTasks()
        case .tasks where !removedTasks.isEmpty: restoreRemovedTasks()
        case .finish where finishedTask != nil: undoFinish()
        case .dueMove where !movedDueTasks.isEmpty: undoDueMove()
        case .sorting where isSortedByDueDay: undoSorting()
        case .session where removedSession != nil: restoreRemovedSession()
        case .session where addedSession != nil: undoAddedSession()
        case .session where editedSession != nil: undoEditedSession()
        default: return false
        }
        return true
    }

    public func beginFocus() {
        forgetTaskChange()
        unfinishedFocus = nil
        guard data.focusTaskID != data.activeTaskID || data.interruptions != nil else { return }
        data.focusTaskID = data.activeTaskID
        data.interruptions = nil
        save()
    }

    public func countInterruption() {
        data.interruptions = min(Self.mostInterruptions, (data.interruptions ?? 0) + 1)
        save()
    }

    public func takeBackInterruption() {
        guard let count = data.interruptions else { return }
        data.interruptions = count > 1 ? count - 1 : nil
        save()
    }

    public func record(_ completion: PomodoroTimer.Completion) {
        let taskID = completion.phase == .focus ? data.focusTaskID : nil
        let session = SessionRecord(
            phase: completion.phase,
            duration: completion.duration,
            endedAt: completion.endedAt,
            taskID: taskID,
            timeZoneIdentifier: timeZone().identifier,
            interruptions: completion.phase == .focus ? data.interruptions : nil
        )
        if completion.phase == .focus { data.interruptions = nil }
        data.sessions.append(session)
        addCompletedFocuses(1, for: session)
        save()
    }

    public func offerUnfinishedFocus(_ unfinished: PomodoroTimer.Completion) {
        var entry = SessionEntry(
            taskID: data.focusTaskID,
            endedAt: unfinished.endedAt,
            minutes: Int(unfinished.duration / 60)
        )
        entry.interruptions = data.interruptions
        unfinishedFocus = entry.problem(at: unfinished.endedAt) == nil ? entry : nil
    }

    public func forgetUnfinishedFocus() {
        unfinishedFocus = nil
    }

    public func logUnfinishedFocus(at now: Date) {
        guard var entry = unfinishedFocus else { return }
        entry.endedAt = min(entry.endedAt, now)
        unfinishedFocus = nil
        addMissedSession(entry, at: now)
    }

    public func removeSession(at index: Int) {
        guard data.sessions.indices.contains(index) else { return }
        let session = data.sessions.remove(at: index)
        forgetLastChange()
        removedSession = RemovedSession(session: session, index: index)
        remember(.session)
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
    public func addMissedSession(_ missed: SessionEntry, at now: Date) -> Bool {
        guard missed.problem(at: now) == nil else { return false }
        let session = SessionRecord(
            phase: .focus,
            duration: missed.duration,
            endedAt: missed.endedAt,
            taskID: data.tasks.contains { $0.id == missed.taskID } ? missed.taskID : nil,
            timeZoneIdentifier: timeZone().identifier,
            note: missed.savedNote,
            interruptions: missed.interruptions
        )
        let index = insertInOrder(session)
        forgetLastChange()
        addedSession = AddedSession(session: session, index: index)
        remember(.session)
        addCompletedFocuses(1, for: session)
        save()
        return true
    }

    public func keepSplit(offeredBy controller: TimerController) {
        guard let split = controller.takeOutSplit() else { return }
        let session = SessionRecord(
            phase: .focus,
            duration: split.part.duration,
            endedAt: split.part.endedAt,
            taskID: split.taskID,
            timeZoneIdentifier: timeZone().identifier
        )
        _ = insertInOrder(session)
        forgetLastChange()
        addCompletedFocuses(1, for: session)
        save()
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

    public func index(of saved: SavedSession) -> Int? {
        if data.sessions.indices.contains(saved.index), data.sessions[saved.index] == saved.session {
            return saved.index
        }
        return data.sessions.firstIndex(of: saved.session)
    }

    public func sessions(overlapping entry: SessionEntry, except saved: SavedSession? = nil) -> [SessionRecord] {
        let excluded = saved.flatMap { self.index(of: $0) }
        return data.sessions.enumerated()
            .filter { $0.offset != excluded && entry.overlaps($0.element) }
            .map(\.element)
    }

    @discardableResult
    public func updateSession(_ saved: SavedSession, to entry: SessionEntry, at now: Date) -> Bool {
        guard entry.problem(at: now) == nil, let index = self.index(of: saved) else { return false }
        let old = saved.session
        guard entry != SessionEntry(of: old) else { return true }
        let isKnownTask = entry.taskID == old.taskID || data.tasks.contains { $0.id == entry.taskID }
        let session = SessionRecord(
            phase: old.phase,
            duration: entry.minutes == SessionEntry(of: old).minutes ? old.duration : entry.duration,
            endedAt: entry.endedAt,
            taskID: old.phase == .focus && isKnownTask ? entry.taskID : nil,
            timeZoneIdentifier: old.timeZoneIdentifier,
            note: entry.savedNote,
            interruptions: old.interruptions
        )
        data.sessions.remove(at: index)
        let newIndex = insertInOrder(session)
        forgetLastChange()
        editedSession = EditedSession(
            before: SavedSession(session: old, index: index),
            after: SavedSession(session: session, index: newIndex)
        )
        remember(.session)
        moveCompletedFocus(from: old, to: session)
        save()
        return true
    }

    public func focusWithoutNote(endedAt end: Date) -> SavedSession? {
        lastFocus(endedAt: end).flatMap { $0.session.note == nil ? $0 : nil }
    }

    public func taskAtItsEstimate(afterFocusEndedAt end: Date) -> TaskItem? {
        guard let taskID = lastFocus(endedAt: end)?.session.taskID else { return nil }
        return openTasks.first { task in
            task.id == taskID && task.estimatedFocuses.map { task.completedFocuses >= $0 } ?? false
        }
    }

    func lastFocus(endedAt end: Date) -> SavedSession? {
        guard let session = data.sessions.last, session.phase == .focus, session.endedAt == end else { return nil }
        return SavedSession(session: session, index: data.sessions.count - 1)
    }

    public func undoEditedSession() {
        guard let edited = editedSession else { return }
        editedSession = nil
        guard let index = self.index(of: edited.after) else { return }
        data.sessions.remove(at: index)
        data.sessions.insert(edited.before.session, at: min(edited.before.index, data.sessions.count))
        moveCompletedFocus(from: edited.after.session, to: edited.before.session)
        save()
    }

    public func replaceData(with newData: TrackerData, keepsFocusTask: Bool) {
        let focusTaskID = keepsFocusTask ? data.focusTaskID : newData.activeTaskID
        let interruptions = keepsFocusTask ? data.interruptions : nil
        data = newData
        data.interruptions = interruptions
        if activeTask?.isDone ?? true { data.activeTaskID = nil }
        data.focusTaskID = data.tasks.contains { $0.id == focusTaskID } ? focusTaskID : nil
        unfinishedFocus = nil
        forgetTaskChange()
        forgetLastChange()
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

    private func insertInOrder(_ session: SessionRecord) -> Int {
        let index = data.sessions.lastIndex { $0.endedAt <= session.endedAt }.map { $0 + 1 } ?? 0
        data.sessions.insert(session, at: index)
        return index
    }

    private func forgetLastChange() {
        removedSession = nil
        addedSession = nil
        editedSession = nil
    }

    private func moveCompletedFocus(from old: SessionRecord, to new: SessionRecord) {
        guard old.taskID != new.taskID else { return }
        addCompletedFocuses(-1, for: old)
        addCompletedFocuses(1, for: new)
    }

    private func addCompletedFocuses(_ change: Int, for session: SessionRecord) {
        guard session.phase == .focus else { return }
        if let index = data.tasks.firstIndex(where: { $0.id == session.taskID }) {
            data.tasks[index].completedFocuses = max(0, data.tasks[index].completedFocuses + change)
        } else if let index = removedTasks.firstIndex(where: { $0.task.id == session.taskID }) {
            removedTasks[index].task.completedFocuses = max(0, removedTasks[index].task.completedFocuses + change)
        }
    }

    private func setActiveTask(_ id: UUID?) {
        if data.focusTaskID != id { onFocusTaskChange?(data.focusTaskID, id) }
        data.activeTaskID = id
        data.focusTaskID = id
    }

    private var currentDay: DueDay { DueDay(Date(), timeZone: timeZone()) }

    private static func cleaned(_ title: String) -> String? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func save() {
        onChange?()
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
