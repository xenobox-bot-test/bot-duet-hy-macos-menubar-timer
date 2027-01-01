import PomodoroCore
import SwiftUI

struct TaskNoteView: View {
    @Environment(\.strings) private var strings
    @Environment(\.openURL) private var openURL
    let task: TaskItem
    let isEditing: Bool
    let isAddingSteps: Bool
    let edit: () -> Void
    let toggle: (TaskNote.Step.ID) -> Void
    let addSteps: (String) -> Void
    let setAddingSteps: (Bool) -> Void
    let finish: (String?) -> Void
    @State private var draft: String
    @State private var step = ""

    init(
        task: TaskItem,
        isEditing: Bool,
        isAddingSteps: Bool = false,
        edit: @escaping () -> Void,
        toggle: @escaping (TaskNote.Step.ID) -> Void = { _ in },
        addSteps: @escaping (String) -> Void = { _ in },
        setAddingSteps: @escaping (Bool) -> Void = { _ in },
        finish: @escaping (String?) -> Void
    ) {
        self.task = task
        self.isEditing = isEditing
        self.isAddingSteps = isAddingSteps
        self.edit = edit
        self.toggle = toggle
        self.addSteps = addSteps
        self.setAddingSteps = setAddingSteps
        self.finish = finish
        _draft = State(initialValue: task.note ?? "")
    }

    var body: some View {
        if isEditing {
            VStack(alignment: .leading, spacing: 4) {
                Text(strings("Note for \(task.title)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                TextField(strings("Next step, link or number"), text: $draft, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(2...5)
                    .takesCursorOnAppear()
                    .accessibilityLabel(strings("Note"))
                    .onSubmit { finish(draft) }
                    .onExitCommand { finish(nil) }
                    .onAppear { draft = task.note ?? "" }
                Text(strings("Start a line with - to make a step. ⌥Return starts a new line."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button(strings("Cancel")) { finish(nil) }
                    Button(strings("Save note")) { finish(draft) }
                }
                .buttonStyle(.link)
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                if let note = task.note {
                    let parts = TaskNote(note)
                    HStack(alignment: .firstTextBaseline) {
                        editButton(note, shown: parts.text ?? parts.progress(in: strings) ?? note)
                        links(TaskLink.urls(in: note))
                        if !isAddingSteps { addButton }
                    }
                    if !parts.steps.isEmpty { list(parts.steps) }
                }
                if isAddingSteps {
                    stepField
                        .id(task.note.map { TaskNote($0).steps.count } ?? 0)
                }
            }
        }
    }

    @ViewBuilder
    private func links(_ urls: [URL]) -> some View {
        if urls.count == 1 {
            Button { openURL(urls[0]) } label: {
                Image(systemName: "link")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
            .help(urls[0].absoluteString)
            .accessibilityLabel(strings("Open the link in the note"))
        } else if !urls.isEmpty {
            Menu {
                ForEach(urls, id: \.self) { url in
                    Button(TaskLink.name(of: url)) { openURL(url) }
                }
            } label: {
                Image(systemName: "link").foregroundStyle(.tint)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .fixedSize()
            .help(strings("Links in the note"))
            .accessibilityLabel(strings("Links in the note"))
            .accessibilityValue(strings("\(urls.count) links"))
        }
    }

    private var addButton: some View {
        Button { setAddingSteps(true) } label: {
            Image(systemName: "plus")
                .frame(width: 16, height: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .help(strings("Add steps"))
        .accessibilityLabel(strings("Add steps to \(task.title)"))
    }

    private var stepField: some View {
        HStack {
            TextField(strings("Next step of \(task.title)"), text: $step)
                .textFieldStyle(.roundedBorder)
                .takesCursorOnAppear()
                .accessibilityLabel(strings("Next step of \(task.title)"))
                .onSubmit {
                    if step.contains(where: { !$0.isWhitespace }) { addSteps(step) } else { setAddingSteps(false) }
                }
                .onExitCommand { setAddingSteps(false) }
            Button(strings("Done")) {
                addSteps(step)
                setAddingSteps(false)
            }
            .buttonStyle(.link)
        }
        .onAppear { step = "" }
    }

    private func editButton(_ note: String, shown: String) -> some View {
        Button(action: edit) {
            Label {
                Text(verbatim: shown)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } icon: {
                Image(systemName: "note.text")
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(note)
        .accessibilityLabel(strings("Edit note"))
        .accessibilityValue(shown)
    }

    private func list(_ steps: [TaskNote.Step]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(steps) { step in
                    Button { toggle(step.id) } label: {
                        Label {
                            Text(verbatim: step.title)
                                .strikethrough(step.isDone)
                                .foregroundStyle(step.isDone ? .secondary : .primary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } icon: {
                            Image(systemName: step.isDone ? "checkmark.square.fill" : "square")
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .frame(height: 18)
                    .help(step.title)
                    .accessibilityLabel(
                        step.isDone ? strings("Mark \(step.title) as not done") : strings("Mark \(step.title) as done")
                    )
                }
            }
            .font(.callout)
        }
        .buttonStyle(.plain)
        .frame(height: min(106, CGFloat(steps.count) * 22 - 4))
        .padding(.leading, 20)
    }
}
