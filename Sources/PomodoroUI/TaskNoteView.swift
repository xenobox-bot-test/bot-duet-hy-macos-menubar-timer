import PomodoroCore
import SwiftUI

struct TaskNoteView: View {
    @Environment(\.strings) private var strings
    let task: TaskItem
    let isEditing: Bool
    let edit: () -> Void
    let toggle: (TaskNote.Step.ID) -> Void
    let finish: (String?) -> Void
    @State private var draft: String

    init(
        task: TaskItem,
        isEditing: Bool,
        edit: @escaping () -> Void,
        toggle: @escaping (TaskNote.Step.ID) -> Void = { _ in },
        finish: @escaping (String?) -> Void
    ) {
        self.task = task
        self.isEditing = isEditing
        self.edit = edit
        self.toggle = toggle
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
        } else if let note = task.note {
            let parts = TaskNote(note)
            VStack(alignment: .leading, spacing: 4) {
                editButton(note, shown: parts.text ?? parts.progress(in: strings) ?? note)
                if !parts.steps.isEmpty { list(parts.steps) }
            }
        }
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
