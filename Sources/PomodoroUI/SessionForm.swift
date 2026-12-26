import PomodoroCore
import SwiftUI

struct SessionForm: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let tracker: Tracker
    let now: Date
    let saved: SavedSession?
    let onClose: () -> Void
    @State private var taskID: UUID?
    @State private var endedAt: Date
    @State private var minutes: String
    @State private var note: String

    init(tracker: Tracker, now: Date, session: SessionEntry, onClose: @escaping () -> Void) {
        self.init(tracker: tracker, now: now, saved: nil, session: session, onClose: onClose)
    }

    init(tracker: Tracker, now: Date, editing saved: SavedSession, onClose: @escaping () -> Void) {
        self.init(tracker: tracker, now: now, saved: saved, session: SessionEntry(of: saved.session), onClose: onClose)
    }

    private init(
        tracker: Tracker,
        now: Date,
        saved: SavedSession?,
        session: SessionEntry,
        onClose: @escaping () -> Void
    ) {
        self.tracker = tracker
        self.now = now
        self.saved = saved
        self.onClose = onClose
        _taskID = State(initialValue: session.taskID)
        _endedAt = State(initialValue: session.endedAt)
        _minutes = State(initialValue: String(session.minutes))
        _note = State(initialValue: session.note)
    }

    private var session: SessionEntry {
        let entered = Int(minutes.trimmingCharacters(in: .whitespaces)) ?? 0
        return SessionEntry(taskID: taskID, endedAt: endedAt, minutes: entered, note: note)
    }

    private var problem: SessionEntry.Problem? { session.problem(at: now) }

    private var message: String? {
        switch problem {
        case .length: return strings("Enter a length from 1 to 180 minutes")
        case .endsInTheFuture: return strings("The end time is in the future")
        case nil: return overlapWarning
        }
    }

    private var overlapWarning: String? {
        let overlapping = tracker.sessions(overlapping: session, except: saved)
        guard let first = overlapping.first else { return nil }
        guard overlapping.count == 1 else { return strings("Overlaps \(overlapping.count) saved sessions") }
        let start = first.endedAt.addingTimeInterval(-first.duration)
        let style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone)
        let times = "\(start.formatted(style)) – \(first.endedAt.formatted(style))"
        let name = first.phase.title(in: strings)
        return strings("Overlaps a saved session: \(name), \(times)")
    }

    private var taskName: String {
        guard let taskID else { return strings("No task") }
        return tracker.data.tasks.first { $0.id == taskID }?.title ?? strings("Deleted task")
    }

    private var deletedTaskID: UUID? {
        guard let id = saved?.session.taskID, !tracker.data.tasks.contains(where: { $0.id == id }) else { return nil }
        return id
    }

    private var hasTask: Bool { saved.map { $0.session.phase == .focus } ?? true }

    private var timeZone: TimeZone {
        saved?.session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? .autoupdatingCurrent
    }

    private func save() {
        let isSaved = saved.map { tracker.updateSession($0, to: session, at: now) }
            ?? tracker.addMissedSession(session, at: now)
        if isSaved { onClose() }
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
            if hasTask {
                row(strings("Task")) {
                    Picker(strings("Task"), selection: $taskID) {
                        Text(strings("No task")).tag(UUID?.none)
                        if let deletedTaskID {
                            Text(strings("Deleted task")).tag(UUID?.some(deletedTaskID))
                        }
                        ForEach(tracker.openTasks + tracker.doneTasks) { task in
                            Text(task.title).tag(UUID?.some(task.id))
                        }
                    }
                    .accessibilityValue(taskName)
                }
            }
            row(strings("Ended at")) {
                DatePicker(strings("Ended at"), selection: $endedAt, in: ...now)
                    .environment(\.timeZone, timeZone)
            }
            row(strings("Length in minutes")) {
                TextField(strings("Length in minutes"), text: $minutes)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 56)
                    .accessibilityLabel(strings("Length in minutes"))
            }
            row(strings("Note")) {
                TextField(strings("Note"), text: $note, prompt: Text(strings("What you did")))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 190)
                    .accessibilityLabel(strings("Note"))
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
                Button(saved == nil ? strings("Add session") : strings("Save changes"), action: save)
                    .disabled(problem != nil)
            }
        }
    }
}
