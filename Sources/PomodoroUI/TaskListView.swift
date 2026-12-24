import PomodoroCore
import SwiftUI

struct TaskListView: View {
    let tracker: Tracker
    @State private var newTitle = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Add a task", text: $newTitle)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    if tracker.addTask(titled: newTitle) != nil { newTitle = "" }
                }
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(tracker.data.tasks) { task in
                        TaskRow(task: task, isActive: task.id == tracker.data.activeTaskID, tracker: tracker)
                    }
                }
            }
            .frame(height: tracker.data.tasks.isEmpty ? 0 : min(140, CGFloat(tracker.data.tasks.count) * 26))
        }
    }
}

private struct TaskRow: View {
    let task: TaskItem
    let isActive: Bool
    let tracker: Tracker

    var body: some View {
        HStack {
            Button {
                tracker.toggleDone(task.id)
            } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
            }
            .accessibilityLabel(task.isDone ? "Mark as not done" : "Mark as done")
            Button {
                tracker.selectTask(task.id)
            } label: {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .fontWeight(isActive ? .semibold : .regular)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .disabled(task.isDone)
            if isActive { Image(systemName: "target").foregroundStyle(.red) }
            Text("\(task.completedFocuses)").monospacedDigit().foregroundStyle(.secondary)
            Button {
                tracker.removeTask(task.id)
            } label: {
                Image(systemName: "trash")
            }
            .accessibilityLabel("Delete task")
        }
        .buttonStyle(.plain)
    }
}
