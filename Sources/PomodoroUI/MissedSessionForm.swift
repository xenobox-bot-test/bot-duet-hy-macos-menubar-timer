import PomodoroCore
import SwiftUI

struct MissedSessionForm: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let tracker: Tracker
    let now: Date
    let onClose: () -> Void
    @State private var taskID: UUID?
    @State private var endedAt: Date
    @State private var minutes: String

    init(tracker: Tracker, now: Date, session: MissedSession, onClose: @escaping () -> Void) {
        self.tracker = tracker
        self.now = now
        self.onClose = onClose
        _taskID = State(initialValue: session.taskID)
        _endedAt = State(initialValue: session.endedAt)
        _minutes = State(initialValue: String(session.minutes))
    }

    private var session: MissedSession {
        let entered = Int(minutes.trimmingCharacters(in: .whitespaces)) ?? 0
        return MissedSession(taskID: taskID, endedAt: endedAt, minutes: entered)
    }

    private var problem: MissedSession.Problem? { session.problem(at: now) }

    private var message: String? {
        switch problem {
        case .length: return strings("Enter a length from 1 to 180 minutes")
        case .endsInTheFuture: return strings("The end time is in the future")
        case nil: return overlapWarning
        }
    }

    private var overlapWarning: String? {
        let overlapping = tracker.data.sessions.filter(session.overlaps)
        guard let first = overlapping.first else { return nil }
        guard overlapping.count == 1 else { return strings("Overlaps \(overlapping.count) saved sessions") }
        let start = first.endedAt.addingTimeInterval(-first.duration)
        let style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        let times = "\(start.formatted(style)) – \(first.endedAt.formatted(style))"
        let name = first.phase.title(in: strings)
        return strings("Overlaps a saved session: \(name), \(times)")
    }

    private var taskName: String {
        tracker.data.tasks.first { $0.id == taskID }?.title ?? strings("No task")
    }

    private func row(_ title: String, @ViewBuilder control: () -> some View) -> some View {
        HStack {
            Text(title)
                .accessibilityHidden(true)
            Spacer()
            control()
                .labelsHidden()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            row(strings("Task")) {
                Picker(strings("Task"), selection: $taskID) {
                    Text(strings("No task")).tag(UUID?.none)
                    ForEach(tracker.openTasks + tracker.doneTasks) { task in
                        Text(task.title).tag(UUID?.some(task.id))
                    }
                }
                .accessibilityValue(taskName)
            }
            row(strings("Ended at")) {
                DatePicker(strings("Ended at"), selection: $endedAt, in: ...now)
            }
            row(strings("Length in minutes")) {
                TextField(strings("Length in minutes"), text: $minutes)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 56)
                    .accessibilityLabel(strings("Length in minutes"))
            }
            if let message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(problem == nil ? Color.orange : Color.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button(strings("Cancel"), action: onClose)
                Button(strings("Add session")) {
                    if tracker.addMissedSession(session, at: now) { onClose() }
                }
                .disabled(problem != nil)
            }
        }
    }
}
