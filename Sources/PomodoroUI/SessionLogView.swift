import PomodoroCore
import SwiftUI

struct SessionLogView: View {
    @Environment(\.strings) private var strings
    let tracker: Tracker
    let now: Date
    let focusDuration: TimeInterval
    @Bindable var selection: SessionLogSelection

    var body: some View {
        FoldingSection(title: strings("Session log"), isOpen: $selection.isOpen) {
            SessionLog(tracker: tracker, now: now, focusDuration: focusDuration, selection: selection)
                .padding(.top, 6)
        }
    }
}

struct SessionLog: View {
    let tracker: Tracker
    let now: Date
    let focusDuration: TimeInterval
    let selection: SessionLogSelection
    @State private var editing: SavedSession?

    var body: some View {
        VStack(spacing: 8) {
            if let editing, tracker.index(of: editing) != nil {
                SessionForm(tracker: tracker, now: now, editing: editing) { self.editing = nil }
                    .id(editing)
            } else {
                MissedSessionEntry(tracker: tracker, now: now, focusDuration: focusDuration)
            }
            SessionLogList(tracker: tracker, selection: selection) { editing = $0 }
        }
    }
}

struct MissedSessionEntry: View {
    @Environment(\.strings) private var strings
    let tracker: Tracker
    let now: Date
    let focusDuration: TimeInterval
    @State private var isAdding = false

    private var suggestion: SessionEntry {
        let minute = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.down) * 60)
        return SessionEntry(
            taskID: tracker.data.activeTaskID,
            endedAt: minute,
            minutes: Int((focusDuration / 60).rounded())
        )
    }

    var body: some View {
        if isAdding {
            SessionForm(tracker: tracker, now: now, session: suggestion) { isAdding = false }
        } else {
            Button(strings("Add a missed session")) { isAdding = true }
                .buttonStyle(.link)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SessionLogList: View {
    private static let limit = 50

    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let tracker: Tracker
    @Bindable var selection: SessionLogSelection
    var onEdit: (SavedSession) -> Void = { _ in }
    var copy: (String) -> Void = { Clipboard.copy($0) }

    private var shownIndices: [Int] {
        if let task = selection.task { return TaskSessions(of: task, in: tracker.data).indices.reversed() }
        let sessions = tracker.data.sessions
        guard let day = selection.day else { return sessions.indices.suffix(Self.limit).reversed() }
        return SessionLogDays.indices(on: day, in: sessions).reversed()
    }

    var body: some View {
        VStack(spacing: 8) {
            if tracker.removedSession != nil {
                HStack {
                    Text(strings("Session deleted"))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(strings("Undo"), action: tracker.restoreRemovedSession)
                        .buttonStyle(.link)
                }
            }
            if tracker.addedSession != nil {
                HStack {
                    Text(strings("Session added"))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(strings("Undo"), action: tracker.undoAddedSession)
                        .buttonStyle(.link)
                }
            }
            if tracker.editedSession != nil {
                HStack {
                    Text(strings("Session changed"))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(strings("Undo"), action: tracker.undoEditedSession)
                        .buttonStyle(.link)
                }
            }
            if tracker.data.sessions.isEmpty {
                Text(strings("No sessions yet"))
                    .foregroundStyle(.secondary)
            } else {
                let search = selection.task == nil ? SessionSearch(selection.query, in: tracker.data) : nil
                let indices = search.map { Array($0.indices.reversed()) } ?? shownIndices
                if selection.task == nil,
                   !selection.query.isEmpty || tracker.data.sessions.count >= SessionSearch.smallestLog {
                    SessionSearchField(query: $selection.query)
                }
                if let search {
                    Text(search.indices.isEmpty ? strings("No matching sessions") : search.summary(in: strings))
                        .foregroundStyle(.secondary)
                } else if let task = selection.task {
                    SessionLogTaskHeader(focus: TaskSessions(of: task, in: tracker.data).focus) { selection.task = nil }
                } else {
                    SessionLogDayPicker(sessions: tracker.data.sessions, shown: indices, day: $selection.day)
                }
                if search == nil, selection.day != nil,
                   let timeline = DayTimeline(sessions: indices.map { tracker.data.sessions[$0] }) {
                    DayTimelineView(timeline: timeline)
                }
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(indices, id: \.self) { index in
                            let session = tracker.data.sessions[index]
                            SessionRow(
                                session: session,
                                taskName: taskName(of: session),
                                onEdit: { onEdit(SavedSession(session: session, index: index)) },
                                onDelete: { tracker.removeSession(at: index) }
                            )
                        }
                    }
                }
                .frame(height: min(160, indices.reduce(0) { $0 + SessionRow.height(of: tracker.data.sessions[$1]) }))
                .id(selection.day)
                .id(selection.task)
                .id(selection.query)
                if search == nil, selection.task == nil, let day = selection.day,
                   let text = dayText(of: indices, on: day) {
                    CopyTextButton(text: text, copy: copy)
                }
            }
        }
    }

    private func dayText(of indices: [Int], on day: Date) -> String? {
        SessionDayText.text(
            of: indices.reversed().map { tracker.data.sessions[$0] },
            tasks: tracker.data.tasks,
            date: day.formatted(.dateTime.weekday().month().day().year().locale(locale)),
            locale: locale,
            in: strings
        )
    }

    private func taskName(of session: SessionRecord) -> String? {
        session.taskID.map { id in
            tracker.data.tasks.first { $0.id == id }?.title ?? strings("Deleted task")
        }
    }
}

private struct SessionSearchField: View {
    @Environment(\.strings) private var strings
    @Binding var query: String

    var body: some View {
        HStack {
            TextField(strings("Find by task or note"), text: $query)
                .textFieldStyle(.roundedBorder)
                .onExitCommand { query = "" }
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(strings("Show all sessions"))
                .accessibilityLabel(strings("Show all sessions"))
            }
        }
    }
}

private struct SessionLogTaskHeader: View {
    @Environment(\.strings) private var strings
    let focus: TaskFocus
    let onClose: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                Text(TagColor.marked(focus.name(in: strings)))
                    .italic(focus.title == nil)
                    .lineLimit(1)
                Text(focus.summary(in: strings))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Button(strings("Show all tasks"), action: onClose)
                .buttonStyle(.link)
                .fixedSize()
        }
    }
}

private struct SessionLogDayPicker: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let sessions: [SessionRecord]
    let shown: [Int]
    @Binding var day: Date?

    var body: some View {
        let earlier = SessionLogDays.previous(before: day, in: sessions)
        HStack {
            turnButton(strings("Earlier day"), "chevron.left", isEnabled: earlier != nil) { day = earlier }
            VStack(spacing: 0) {
                if let day {
                    Text(day.formatted(.dateTime.weekday().month().day().year().locale(locale)))
                    Text(summary(of: shown.map { sessions[$0] }, on: day))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(strings("Latest sessions"))
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            turnButton(strings("Later day"), "chevron.right", isEnabled: day != nil) {
                day = day.flatMap { SessionLogDays.next(after: $0, in: sessions) }
            }
        }
    }

    private func summary(of sessions: [SessionRecord], on day: Date) -> String {
        let interruptions = SessionRecord.interruptions(in: sessions)
        return [
            DailyStatistics(sessions: sessions, day: day).summary(in: strings),
            interruptions > 0 ? strings("Interrupted: \(interruptions)") : nil
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
    }

    private func turnButton(
        _ title: String,
        _ symbol: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { Image(systemName: symbol) }
            .buttonStyle(.borderless)
            .disabled(!isEnabled)
            .help(title)
            .accessibilityLabel(title)
    }
}

private struct SessionRow: View {
    static func height(of session: SessionRecord) -> CGFloat { session.note == nil ? 40 : 56 }

    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let session: SessionRecord
    let taskName: String?
    let onEdit: () -> Void
    let onDelete: () -> Void

    private var minutes: Int { Int(session.duration / 60) }

    private var endedAt: String {
        let zone = session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? .autoupdatingCurrent
        return session.endedAt.formatted(Date.FormatStyle(
            date: .abbreviated,
            time: .shortened,
            locale: locale,
            timeZone: zone
        ))
    }

    private var name: String {
        [session.phase.title(in: strings), taskName].compactMap { $0 }.joined(separator: ": ")
    }

    var body: some View {
        HStack {
            HStack {
                VStack(alignment: .leading) {
                    Text(TagColor.marked(name))
                        .lineLimit(1)
                    Text(endedAt)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let note = session.note {
                        Text(note)
                            .font(.caption)
                            .lineLimit(1)
                            .help(note)
                    }
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text(strings("\(minutes) min"))
                    if let count = session.interruptions {
                        Label(String(count), systemImage: "hand.raised")
                            .font(.caption)
                            .help(strings("Interrupted: \(count)"))
                            .accessibilityLabel(strings("Interrupted: \(count)"))
                    }
                }
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Button(action: onEdit) {
                Image(systemName: "pencil")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(strings("Edit \(name), \(endedAt)"))
            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(strings("Delete \(name), \(endedAt)"))
        }
    }
}
