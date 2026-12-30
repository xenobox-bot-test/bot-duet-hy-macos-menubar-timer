import PomodoroCore
import SwiftUI

struct TaskListView: View {
    private static let visibleRows = 5

    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    let tracker: Tracker
    let controller: TimerController?
    let today: DueDay
    let copy: (String) -> Void
    @State private var copiedCount: Int?
    @State private var newTitle: String
    @State private var showsDone: Bool
    @State private var query: String
    @State private var showsDueOnly = false
    @State private var chosenTag: String?
    @State private var editedNote: UUID?
    @State private var taskGettingSteps: UUID?
    @FocusState private var isAdding: Bool

    init(
        tracker: Tracker,
        controller: TimerController? = nil,
        today: DueDay = DueDay(.now),
        showsDone: Bool = false,
        query: String = "",
        newTitle: String = "",
        chosenTag: String? = nil,
        copy: @escaping (String) -> Void = { Clipboard.copy($0) }
    ) {
        self.copy = copy
        self.tracker = tracker
        self.controller = controller
        self.today = today
        _showsDone = State(initialValue: showsDone)
        _query = State(initialValue: query)
        _newTitle = State(initialValue: newTitle)
        _chosenTag = State(initialValue: chosenTag)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField(strings("Add a task"), text: $newTitle)
                    .textFieldStyle(.roundedBorder)
                    .focused($isAdding)
                    .onSubmit { addTask() }
                    .onChange(of: newTitle) { _, text in addPastedLines(text) }
                    .help(strings("End with /3 to plan 3 focus sessions, /50m for their length or @fri for a due date"))
                if let controller, newTitle.contains(where: { !$0.isWhitespace }) {
                    Button {
                        if let task = addTask() { tracker.startFocus(on: task.id, with: controller) }
                    } label: {
                        Image(systemName: "play.fill")
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.return, modifiers: .command)
                    .help(strings("Add this task and start focus (⌘Return)"))
                    .accessibilityLabel(strings("Add this task and start focus"))
                }
            }
            tagChoices
            if let typedDetails {
                Text(typedDetails)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                suggestions
            }
            TaskChangeNotice(tracker: tracker)
            if let copiedCount {
                Text(strings("Tasks copied: \(copiedCount)"))
                    .foregroundStyle(.secondary)
            }
            if isLong || !query.isEmpty { searchField }
            if TaskSearch.words(in: query).isEmpty {
                overdueNotice
                if canFilter { dueFilter }
                if isFiltered || tagGroup != nil { rows(shownTasks) } else { allTasks }
            } else {
                foundTasks
            }
            if let task = notedTask {
                TaskNoteView(
                    task: task,
                    isEditing: task.id == editedNote,
                    isAddingSteps: task.id == taskGettingSteps,
                    edit: { edit(noteOf: task.id) },
                    toggle: { tracker.toggleStep($0, for: task.id) },
                    addSteps: { tracker.addSteps($0, to: task.id) },
                    setAddingSteps: { taskGettingSteps = $0 ? task.id : nil }
                ) { note in
                    if let note { tracker.setNote(note, for: task.id) }
                    editedNote = nil
                }
                .id(task.id)
            }
        }
        .onChange(of: canFilter) { _, canFilter in
            if !canFilter { showsDueOnly = false }
        }
        .task(id: copiedCount) {
            guard copiedCount != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { copiedCount = nil }
        }
        .background {
            Group {
                Button(strings("Copy the task list"), action: copyList)
                    .keyboardShortcut("c", modifiers: [.command, .option])
                Button(strings("Sort by due date"), action: tracker.sortByDueDay)
                    .keyboardShortcut("s", modifiers: [.command, .option])
                Button(strings("Add a task")) { isAdding = true }
                    .keyboardShortcut("n")
                Button(strings("Edit note")) { edit(noteOf: tracker.data.activeTaskID) }
                    .keyboardShortcut("n", modifiers: [.command, .option])
                Button(strings("Finish task"), action: finishTask)
                    .keyboardShortcut("d")
                moveButton(strings("Move up"), by: -1, key: .upArrow)
                moveButton(strings("Move down"), by: 1, key: .downArrow)
                ForEach(1...9, id: \.self) { number in
                    Button("\(number)") { pickTask(number) }
                        .keyboardShortcut(KeyEquivalent(Character("\(number)")))
                }
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    private var notedTask: TaskItem? {
        for id in [editedNote, taskGettingSteps] {
            if let id, let task = tracker.data.tasks.first(where: { $0.id == id }) { return task }
        }
        return tracker.activeTask.flatMap { $0.note == nil ? nil : $0 }
    }

    private func edit(noteOf id: UUID?) {
        taskGettingSteps = nil
        editedNote = id
    }

    private func addSteps(to id: UUID) {
        editedNote = nil
        taskGettingSteps = id
    }

    private var typedDetails: String? {
        guard let typed = TypedTask(newTitle, today: today) else { return nil }
        let details = [
            typed.estimate.map { estimate in strings("Estimated focus sessions: \(estimate)") },
            typed.focusMinutes.map { minutes in strings("\(minutes) min focus") },
            typed.dueDay?.fullText(today: today, locale: locale, in: strings)
        ].compactMap { $0 }
        return details.isEmpty ? nil : details.joined(separator: ", ")
    }

    @ViewBuilder private var tagChoices: some View {
        let names = TagCompletion.names(finishing: newTitle, in: tracker.data.tasks)
        if !names.isEmpty {
            HStack(spacing: 10) {
                ForEach(names, id: \.self) { name in
                    Button { newTitle = TagCompletion.finish(newTitle, with: name) } label: {
                        Text(verbatim: "#\(name)").lineLimit(1)
                    }
                    .buttonStyle(.link)
                    .help(strings("Finish the tag"))
                }
            }
            .font(.callout)
        }
    }

    @ViewBuilder private var suggestions: some View {
        let finished = TaskSuggestions.finished(matching: newTitle, in: tracker.data.tasks)
        if !finished.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(finished) { task in
                    Button { addAgain(task) } label: {
                        Label {
                            Text(verbatim: task.title)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } icon: {
                            Image(systemName: "arrow.counterclockwise")
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(strings("Do it again"))
                    .accessibilityLabel(strings("Add \(task.title) again"))
                }
            }
            .font(.callout)
        }
    }

    private var isLong: Bool {
        (showsDone ? tracker.data.tasks : tracker.openTasks).count >= TaskSearch.smallestList
    }

    private var searchField: some View {
        HStack {
            TextField(strings("Find a task"), text: $query)
                .textFieldStyle(.roundedBorder)
                .onExitCommand { query = "" }
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(strings("Show all tasks"))
                .accessibilityLabel(strings("Show all tasks"))
            }
            if canChooseTag, query.isEmpty { tagMenu }
        }
    }

    @ViewBuilder private var overdueNotice: some View {
        let overdue = tracker.overdueTasks(on: today)
        if !overdue.isEmpty {
            HStack {
                Text(strings("Overdue tasks: \(overdue.count)"))
                    .foregroundStyle(.orange)
                Spacer()
                Button(strings("Move to today")) { tracker.moveOverdueTasks(to: today) }
                    .buttonStyle(.link)
            }
            .font(.caption)
        }
    }

    private var tagGroups: [TaskTag.Group] { TaskTag.groups(of: tracker.openTasks) }

    private var canChooseTag: Bool { isLong && tagGroups.count > 1 }

    private var tagGroup: TaskTag.Group? {
        guard let chosenTag, canChooseTag, TaskSearch.words(in: query).isEmpty else { return nil }
        return tagGroups.first { $0.id == chosenTag }
    }

    private var tagMenu: some View {
        Menu {
            Picker(strings("Tag"), selection: $chosenTag) {
                Text(strings("All tasks")).tag(String?.none)
                ForEach(tagGroups) { group in
                    Text(verbatim: "#\(group.tag.name) (\(group.tasks.count))").tag(String?.some(group.id))
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Text(verbatim: "#\(tagGroup?.tag.name ?? "")")
                .lineLimit(1)
                .foregroundStyle(tagGroup == nil ? Color.secondary : Color.accentColor)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .frame(maxWidth: 90)
        .fixedSize(horizontal: tagGroup == nil, vertical: true)
        .help(strings("Show only the tasks with a tag"))
        .accessibilityLabel(strings("Tag"))
        .accessibilityValue(tagGroup?.tag.name ?? strings("All tasks"))
    }

    private var shownTasks: [TaskItem] {
        let tasks = isFiltered ? dueTasks : tracker.openTasks
        guard let tagGroup else { return tasks }
        let ids = Set(tagGroup.tasks.map(\.id))
        return tasks.filter { ids.contains($0.id) }
    }

    private var dueTasks: [TaskItem] { tracker.tasksDue(by: today) }

    private var canFilter: Bool { tracker.openTasks.count > Self.visibleRows && !dueTasks.isEmpty }

    private var isFiltered: Bool {
        showsDueOnly && canFilter && TaskSearch.words(in: query).isEmpty
    }

    private var dueFilter: some View {
        HStack {
            Text(strings("Due today or overdue: \(dueTasks.count)"))
                .font(.caption)
                .foregroundStyle(.orange)
            Spacer()
            Button(showsDueOnly ? strings("Show all tasks") : strings("Show only these")) {
                showsDueOnly.toggle()
            }
            .buttonStyle(.link)
            .font(.caption)
        }
    }

    private var numberedTasks: [TaskItem] {
        Array(TaskSearch.tasks(shownTasks, matching: query).prefix(9))
    }

    private func pickTask(_ number: Int) {
        let tasks = numberedTasks
        guard number <= tasks.count, tasks[number - 1].id != tracker.data.activeTaskID else { return }
        tracker.selectTask(tasks[number - 1].id)
    }

    private func copyList() {
        let checklist = TaskChecklist(
            open: tracker.openTasks,
            done: tracker.doneTasks,
            today: today,
            timeZone: timeZone,
            locale: locale,
            in: strings
        )
        guard let checklist else { return }
        copy(checklist.text)
        copiedCount = checklist.count
    }

    private func finishTask() {
        guard let task = tracker.activeTask, !task.isDone else { return }
        tracker.toggleDone(task.id)
    }

    @ViewBuilder private var foundTasks: some View {
        let found = TaskSearch.tasks(tracker.openTasks + tracker.doneTasks, matching: query)
        if found.isEmpty {
            Text(strings("No matching tasks"))
                .foregroundStyle(.secondary)
        } else {
            rows(found)
        }
    }

    private var allTasks: some View {
        Group {
            rows(tracker.openTasks)
            if !tracker.doneTasks.isEmpty {
                FoldingSection(title: strings("Completed tasks: \(tracker.doneTasks.count)"), isOpen: $showsDone) {
                    VStack(alignment: .trailing, spacing: 6) {
                        if let review = EstimateReview(tasks: tracker.doneTasks) {
                            Text(review.text(in: strings))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .help(strings("Counts completed tasks that had an estimate"))
                        }
                        rows(tracker.doneTasks)
                        if hasOlderDoneTasks {
                            Button(strings("Delete those finished before today")) {
                                tracker.removeDoneTasks(before: today, timeZone: timeZone)
                            }
                            .buttonStyle(.link)
                            .help(strings("Their focus sessions stay in the log"))
                        }
                        if tracker.doneTasks.filter({ !$0.isDaily }).count > 1 {
                            Button(strings("Delete all completed"), action: tracker.removeDoneTasks)
                                .buttonStyle(.link)
                                .help(strings("Their focus sessions stay in the log"))
                        }
                    }
                    .padding(.top, 6)
                }
            }
        }
    }

    private var hasOlderDoneTasks: Bool {
        let older = tracker.doneTasks(before: today, timeZone: timeZone).count
        return older > 0 && older < tracker.doneTasks.filter { !$0.isDaily }.count
    }

    @discardableResult
    private func addTask() -> TaskItem? {
        let task = tracker.addTask(titled: newTitle, today: today)
        if task != nil {
            newTitle = ""
            showsDueOnly = false
            chosenTag = nil
        }
        return task
    }

    private func addAgain(_ task: TaskItem) {
        guard tracker.addAgain(task.id) != nil else { return }
        newTitle = ""
        showsDueOnly = false
        chosenTag = nil
    }

    private func addPastedLines(_ text: String) {
        guard text.contains(where: \.isNewline) else { return }
        let tasks = TaskLines.tasks(in: text)
        if tasks.count > 1 || tasks.first?.note != nil {
            tracker.addTasks(tasks, today: today)
            showsDueOnly = false
            chosenTag = nil
            newTitle = ""
        } else {
            newTitle = tasks.first?.title ?? ""
        }
    }

    private func rows(_ tasks: [TaskItem]) -> some View {
        let numbers = Dictionary(uniqueKeysWithValues: zip(numberedTasks.map(\.id), 1...))
        return ScrollView {
            LazyVStack(spacing: 6) {
                ForEach(tasks) { task in
                    TaskRow(
                        task: task,
                        isActive: task.id == tracker.data.activeTaskID,
                        tracker: tracker,
                        today: today,
                        number: numbers[task.id],
                        startFocus: startAction(for: task),
                        copyList: copyList,
                        editNote: { edit(noteOf: task.id) },
                        addSteps: task.isDone ? nil : { addSteps(to: task.id) }
                    )
                    .equatable()
                }
            }
        }
        .frame(height: min(140, CGFloat(tasks.count) * 26))
    }

    private func startAction(for task: TaskItem) -> (() -> Void)? {
        guard let controller, !task.isDone else { return nil }
        let isInFocus = controller.timer.phase == .focus && controller.timer.isRunning
        if isInFocus, task.id == tracker.data.activeTaskID { return nil }
        return { tracker.startFocus(on: task.id, with: controller) }
    }

    private func moveButton(_ title: String, by offset: Int, key: KeyEquivalent) -> some View {
        Button(title) {
            if let id = tracker.data.activeTaskID { tracker.moveTask(id, by: offset) }
        }
        .keyboardShortcut(key, modifiers: [.command, .option])
    }
}

struct TaskChangeNotice: View {
    @Environment(\.strings) private var strings
    let tracker: Tracker

    var body: some View {
        let removed = tracker.removedTasks
        if tracker.addedTasks.count == 1, let added = tracker.data.tasks.first(where: { tracker.addedTasks.contains($0.id) }) {
            notice(strings("Added \(added.title)"), undo: tracker.takeBackAddedTasks, dismiss: tracker.forgetTaskChange)
        } else if !tracker.addedTasks.isEmpty {
            notice(strings("Added \(tracker.addedTasks.count) tasks"), undo: tracker.takeBackAddedTasks, dismiss: tracker.forgetTaskChange)
        } else if removed.count == 1 {
            notice(strings("Deleted \(removed[0].task.title)"), undo: tracker.restoreRemovedTasks, dismiss: tracker.forgetTaskChange)
        } else if !removed.isEmpty {
            notice(strings("Deleted \(removed.count) tasks"), undo: tracker.restoreRemovedTasks, dismiss: tracker.forgetTaskChange)
        }
        if let finished = tracker.finishedTask {
            notice(strings("Finished \(finished.title)"), undo: tracker.undoFinish, dismiss: tracker.forgetFinish)
        }
        let moved = tracker.movedDueTasks
        if !moved.isEmpty {
            notice(strings("Moved to today: \(moved.count)"), undo: tracker.undoDueMove, dismiss: tracker.forgetDueMove)
        }
        if tracker.isSortedByDueDay {
            notice(strings("Sorted by due date"), undo: tracker.undoSorting, dismiss: tracker.forgetSorting)
        }
    }

    private func notice(_ text: String, undo: @escaping () -> Void, dismiss: @escaping () -> Void) -> some View {
        HStack {
            Text(text)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(strings("Undo"), action: undo)
                .buttonStyle(.link)
            Button(action: dismiss) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help(strings("Dismiss"))
            .accessibilityLabel(strings("Dismiss"))
        }
    }
}

struct DraggableButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onTapGesture(perform: configuration.trigger)
    }
}

struct TaskRow: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @Environment(\.openURL) private var openURL
    let task: TaskItem
    let isActive: Bool
    let tracker: Tracker
    let today: DueDay
    let number: Int?
    let startFocus: (() -> Void)?
    let copyList: (() -> Void)?
    let editNote: (() -> Void)?
    let addSteps: (() -> Void)?
    let shown: Shown
    @State private var draft: String?
    @State private var isDropTarget = false

    init(
        task: TaskItem,
        isActive: Bool,
        tracker: Tracker,
        today: DueDay = DueDay(.now),
        number: Int? = nil,
        startFocus: (() -> Void)? = nil,
        copyList: (() -> Void)? = nil,
        editNote: (() -> Void)? = nil,
        addSteps: (() -> Void)? = nil,
        draft: String? = nil
    ) {
        self.task = task
        self.isActive = isActive
        self.tracker = tracker
        self.today = today
        self.number = number
        self.startFocus = startFocus
        self.copyList = copyList
        self.editNote = editNote
        self.addSteps = addSteps
        shown = Shown(
            task: task,
            isActive: isActive,
            tracker: ObjectIdentifier(tracker),
            today: today,
            number: number,
            canStart: startFocus != nil,
            canCopy: copyList != nil,
            canNote: editNote != nil
        )
        _draft = State(initialValue: draft)
    }

    var body: some View {
        HStack {
            Button {
                tracker.toggleDone(task.id)
            } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
            }
            .accessibilityLabel(task.isDone ? strings("Mark \(task.title) as not done") : strings("Mark \(task.title) as done"))
            if draft != nil {
                TextField(strings("Task name"), text: Binding(get: { draft ?? "" }, set: { if draft != nil { draft = $0 } }))
                    .textFieldStyle(.roundedBorder)
                    .takesCursorOnAppear()
                    .onSubmit(finishRenaming)
                    .onExitCommand { draft = nil }
                if !task.isDaily { dueMenu }
                repetitionMenu
                estimate
                Button(action: finishRenaming) {
                    Image(systemName: "checkmark")
                }
                .accessibilityLabel(strings("Finish editing"))
            } else {
                title
                if let link = TaskLink.url(in: task.title) {
                    Button { openURL(link) } label: {
                        Image(systemName: "link")
                    }
                    .foregroundStyle(.tint)
                    .help(link.absoluteString)
                    .accessibilityLabel(strings("Open the link of \(task.title)"))
                }
                if let note = task.note, let editNote {
                    let progress = TaskNote(note).progress(in: strings)
                    Button(action: editNote) {
                        Image(systemName: progress == nil ? "note.text" : "checklist")
                    }
                    .foregroundStyle(.secondary)
                    .help(progress ?? note)
                    .accessibilityLabel(strings("Edit the note of \(task.title)"))
                    .accessibilityValue(progress ?? "")
                }
                if isActive { Image(systemName: "target").foregroundStyle(.red).accessibilityHidden(true) }
                if let repetitionText {
                    Image(systemName: "repeat")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .help(repetitionText)
                        .accessibilityHidden(true)
                }
                if let focusMinutes {
                    Text(strings("\(focusMinutes) min"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .help(strings("\(focusMinutes) min focus"))
                        .accessibilityHidden(true)
                }
                if let dueDay {
                    Text(dueDay.shortText(today: today, locale: locale, in: strings))
                        .font(.caption)
                        .foregroundStyle(dueColor(dueDay))
                        .fixedSize()
                        .help(dueDay.fullText(today: today, locale: locale, in: strings))
                        .accessibilityHidden(true)
                }
                if let doneText {
                    Text(doneText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .help(strings("Finished: \(doneText)"))
                        .accessibilityHidden(true)
                }
                Text(task.progressText)
                    .monospacedDigit()
                    .foregroundStyle(task.isPastEstimate ? Color.orange : Color.secondary)
                    .help(progress)
                    .accessibilityHidden(true)
                if let startFocus {
                    Button(action: startFocus) {
                        Image(systemName: "play.fill")
                    }
                    .help(strings("Start focus on \(task.title)"))
                    .accessibilityLabel(strings("Start focus on \(task.title)"))
                }
                Button {
                    draft = task.title
                } label: {
                    Image(systemName: "pencil")
                }
                .accessibilityLabel(strings("Edit \(task.title)"))
                Button {
                    tracker.removeTask(task.id)
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel(strings("Delete \(task.title)"))
            }
        }
        .buttonStyle(.plain)
        .background(isDropTarget ? Color.accentColor.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 4))
        .contextMenu {
            moveButtons
            repetitionPicker
            if !task.isDaily { duePicker }
            lengthPicker
            if let editNote { Button(task.note == nil ? strings("Write a note") : strings("Edit note"), action: editNote) }
            if let addSteps { Button(strings("Add steps"), action: addSteps) }
            if task.isDone, !task.isDaily { Button(strings("Do it again")) { tracker.addAgain(task.id) } }
            if !task.isDone { Button(strings("Sort by due date"), action: tracker.sortByDueDay) }
            if let copyList { Button(strings("Copy the task list"), action: copyList) }
        }
        .draggable(task.id.uuidString) { Text(task.title).padding(4) }
        .dropDestination(for: String.self) { items, _ in
            guard let id = items.first.flatMap(UUID.init(uuidString:)) else { return false }
            return tracker.moveTask(id, toPlaceOf: task.id)
        } isTargeted: { isDropTarget = $0 }
    }

    @ViewBuilder private var moveButtons: some View {
        Button(strings("Move to top")) { tracker.moveTaskToTop(task.id) }
            .disabled(!tracker.canMoveTask(task.id, by: -1))
        Button(strings("Move up")) { tracker.moveTask(task.id, by: -1) }
            .disabled(!tracker.canMoveTask(task.id, by: -1))
        Button(strings("Move down")) { tracker.moveTask(task.id, by: 1) }
            .disabled(!tracker.canMoveTask(task.id, by: 1))
    }

    private var name: some View {
        Text(task.title)
            .fontWeight(isActive ? .semibold : .regular)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
    }

    func pick(clicks: Int) {
        guard clicks == 2 else { return tracker.selectTask(task.id) }
        if tracker.data.activeTaskID != task.id { tracker.selectTask(task.id) }
        draft = task.title
    }

    private var title: some View {
        Group {
            if task.isDone {
                name.foregroundStyle(.secondary)
            } else {
                Button { pick(clicks: MouseClicks.current) } label: { name }
                    .buttonStyle(DraggableButtonStyle())
            }
        }
        .help(number.map { "\(task.title) (⌘\($0))" } ?? task.title)
        .accessibilityValue(status)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityActions {
            if tracker.canMoveTask(task.id, by: -2) {
                Button(strings("Move to top")) { tracker.moveTaskToTop(task.id) }
            }
            if tracker.canMoveTask(task.id, by: -1) {
                Button(strings("Move up")) { tracker.moveTask(task.id, by: -1) }
            }
            if tracker.canMoveTask(task.id, by: 1) {
                Button(strings("Move down")) { tracker.moveTask(task.id, by: 1) }
            }
            if task.isDone, !task.isDaily {
                Button(strings("Do it again")) { tracker.addAgain(task.id) }
            }
        }
    }

    private var status: String {
        let due = dueDay?.fullText(today: today, locale: locale, in: strings)
        return [progress, focusMinutes.map { minutes in strings("\(minutes) min focus") }, repetitionText, due, doneText.map { text in strings("Finished: \(text)") }]
            .compactMap { $0 }
            .joined(separator: ", ")
    }

    private var dueDay: DueDay? { task.isDone ? nil : task.dueDay }

    private var focusMinutes: Int? { task.isDone || task.focusLength == nil ? nil : task.focusMinutes }

    private var doneText: String? {
        guard task.isDone, let doneAt = task.doneAt else { return nil }
        let day = DueDay(doneAt, timeZone: timeZone)
        if day == today {
            return doneAt.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone))
        }
        return day == today.adding(days: -1)
            ? strings("Yesterday")
            : day.menuText(today: today, locale: locale, in: strings)
    }

    private func dueColor(_ day: DueDay) -> Color {
        if day.isBefore(today) { return .red }
        return day == today ? .orange : .secondary
    }

    private var duePicker: some View {
        Picker(
            strings("Due date"),
            selection: Binding(get: { task.dueDay }, set: { tracker.setDueDay($0, for: task.id) })
        ) {
            Text(strings("No due date")).tag(DueDay?.none)
            ForEach(DueDay.choices(from: today, keeping: task.dueDay), id: \.self) { day in
                Text(day.menuText(today: today, locale: locale, in: strings)).tag(DueDay?.some(day))
            }
        }
    }

    private var lengthPicker: some View {
        Picker(
            strings("Focus length"),
            selection: Binding(get: { task.focusMinutes }, set: { tracker.setFocusMinutes($0, for: task.id) })
        ) {
            Text(strings("As in the settings")).tag(Int?.none)
            ForEach(task.focusMinuteChoices, id: \.self) { minutes in
                Text(strings("\(minutes) min")).tag(Int?.some(minutes))
            }
        }
    }

    private var dueMenu: some View {
        Menu {
            duePicker.pickerStyle(.inline).labelsHidden()
        } label: {
            Image(systemName: "calendar")
                .foregroundStyle(task.dueDay == nil ? Color.secondary : Color.accentColor)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(strings("Due date"))
        .accessibilityLabel(strings("Due date"))
        .accessibilityValue(task.dueDay?.menuText(today: today, locale: locale, in: strings) ?? strings("not set"))
    }

    private var repetitionPicker: some View {
        Picker(
            strings("Repeat"),
            selection: Binding(get: { task.repetition }, set: { tracker.setRepetition($0, for: task.id) })
        ) {
            Text(strings("Does not repeat")).tag(TaskRepetition?.none)
            Text(strings("Every day")).tag(TaskRepetition?.some(.everyDay))
            Text(strings("Weekdays")).tag(TaskRepetition?.some(.weekdays))
            ForEach(TaskRepetition.weekdayChoices(), id: \.self) { weekday in
                let name = TaskRepetition.name(ofWeekday: weekday, locale: locale)
                Text(strings("Every \(name)")).tag(TaskRepetition?.some(.weekly(on: weekday)))
            }
        }
    }

    private var repetitionMenu: some View {
        Menu {
            repetitionPicker.pickerStyle(.inline).labelsHidden()
        } label: {
            Image(systemName: "repeat")
                .foregroundStyle(task.isDaily ? Color.accentColor : Color.secondary)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(strings("Repeat"))
        .accessibilityLabel(strings("Repeat"))
        .accessibilityValue(repetitionText ?? strings("Does not repeat"))
    }

    private var repetitionText: String? {
        switch task.repetition {
        case .everyDay: return strings("Repeats every day")
        case .weekdays: return strings("Repeats on weekdays")
        case .weekly(let weekday)?:
            let name = TaskRepetition.name(ofWeekday: weekday, locale: locale)
            return strings("Repeats every \(name)")
        case nil: return nil
        }
    }

    private var estimate: some View {
        Stepper(
            value: Binding(get: { task.estimatedFocuses ?? 0 }, set: { tracker.setEstimate($0, for: task.id) }),
            in: TaskItem.estimateRange
        ) {
            Text(task.estimatedFocuses.map { "/\($0)" } ?? "/–")
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .fixedSize()
        .help(strings("Estimated focus sessions"))
        .accessibilityAdjustable(
            strings("Estimated focus sessions"),
            value: task.estimatedFocuses.map { "\($0)" } ?? strings("not set"),
            current: task.estimatedFocuses ?? 0,
            in: TaskItem.estimateRange
        ) { tracker.setEstimate($0, for: task.id) }
    }

    private var progress: String {
        if let estimate = task.estimatedFocuses {
            return strings("\(task.completedFocuses) of \(estimate) focus sessions done")
        }
        return task.completedFocuses == 1
            ? strings("\(task.completedFocuses) focus session")
            : strings("\(task.completedFocuses) focus sessions")
    }

    private func finishRenaming() {
        if let draft { tracker.renameTask(task.id, to: draft) }
        draft = nil
    }
}

extension TaskRow: Equatable {
    struct Shown: Equatable, Sendable {
        let task: TaskItem
        let isActive: Bool
        let tracker: ObjectIdentifier
        let today: DueDay
        let number: Int?
        let canStart: Bool
        let canCopy: Bool
        let canNote: Bool
    }

    nonisolated static func == (first: TaskRow, second: TaskRow) -> Bool {
        first.shown == second.shown
    }
}
