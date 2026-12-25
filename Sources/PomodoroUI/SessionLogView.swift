import PomodoroCore
import SwiftUI

struct SessionLogView: View {
    @Environment(\.strings) private var strings
    let tracker: Tracker
    let now: Date
    let focusDuration: TimeInterval

    var body: some View {
        DisclosureGroup(strings("Session log")) {
            SessionLog(tracker: tracker, now: now, focusDuration: focusDuration)
                .padding(.top, 6)
        }
    }
}

struct SessionLog: View {
    let tracker: Tracker
    let now: Date
    let focusDuration: TimeInterval
    @State private var editing: SavedSession?

    var body: some View {
        VStack(spacing: 8) {
            if let editing, tracker.index(of: editing) != nil {
                SessionForm(tracker: tracker, now: now, editing: editing) { self.editing = nil }
                    .id(editing)
            } else {
                MissedSessionEntry(tracker: tracker, now: now, focusDuration: focusDuration)
            }
            SessionLogList(tracker: tracker) { editing = $0 }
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
    let tracker: Tracker
    var onEdit: (SavedSession) -> Void = { _ in }

    private var recentSessions: [EnumeratedSequence<[SessionRecord]>.Element] {
        tracker.data.sessions.enumerated().suffix(Self.limit).reversed()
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
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(recentSessions, id: \.offset) { index, session in
                            SessionRow(
                                session: session,
                                taskName: taskName(of: session),
                                onEdit: { onEdit(SavedSession(session: session, index: index)) },
                                onDelete: { tracker.removeSession(at: index) }
                            )
                        }
                    }
                }
                .frame(height: min(160, CGFloat(tracker.data.sessions.count) * 40))
            }
        }
    }

    private func taskName(of session: SessionRecord) -> String? {
        session.taskID.map { id in
            tracker.data.tasks.first { $0.id == id }?.title ?? strings("Deleted task")
        }
    }
}

private struct SessionRow: View {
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
                    Text(name)
                        .lineLimit(1)
                    Text(endedAt)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(strings("\(minutes) min"))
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
