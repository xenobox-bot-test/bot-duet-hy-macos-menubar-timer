import PomodoroCore
import SwiftUI

struct TaskNoteView: View {
    @Environment(\.strings) private var strings
    let task: TaskItem
    let isEditing: Bool
    let edit: () -> Void
    let finish: (String?) -> Void
    @State private var draft: String

    init(task: TaskItem, isEditing: Bool, edit: @escaping () -> Void, finish: @escaping (String?) -> Void) {
        self.task = task
        self.isEditing = isEditing
        self.edit = edit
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
                HStack {
                    Spacer()
                    Button(strings("Cancel")) { finish(nil) }
                    Button(strings("Save note")) { finish(draft) }
                }
                .buttonStyle(.link)
            }
        } else if let note = task.note {
            Button(action: edit) {
                Label {
                    Text(verbatim: note)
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
            .accessibilityValue(note)
        }
    }
}
