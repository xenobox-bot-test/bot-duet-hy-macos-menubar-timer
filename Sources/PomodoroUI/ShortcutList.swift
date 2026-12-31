import PomodoroCore
import SwiftUI

struct ShortcutList: View {
    @Environment(\.strings) private var strings
    let preferences: AppPreferences
    @State private var isOpen: Bool
    @State private var recording: ShortcutRecording

    init(preferences: AppPreferences, isOpen: Bool = false) {
        self.preferences = preferences
        _isOpen = State(initialValue: isOpen)
        _recording = State(initialValue: ShortcutRecording(preferences: preferences))
    }

    private struct Shortcut {
        let keys: String
        let name: String
    }

    private var shortcuts: [Shortcut] {
        [
            Shortcut(keys: "⌘P", name: strings("Start or pause")),
            Shortcut(keys: strings("⌥ click"), name: strings("Menu bar icon: start or pause")),
            Shortcut(keys: "⌘K", name: strings("Skip to the next phase")),
            Shortcut(keys: "⌘R", name: strings("Start this phase over")),
            Shortcut(keys: "⌘=  ⌘-", name: strings("5 minutes longer or shorter")),
            Shortcut(keys: "⌘I", name: strings("Count an interruption")),
            Shortcut(keys: "⌘N", name: strings("Write a new task")),
            Shortcut(keys: "⌘1 – ⌘9", name: strings("Pick a task")),
            Shortcut(keys: "⌥⌘↑  ⌥⌘↓", name: strings("Move the picked task")),
            Shortcut(keys: "⌘D", name: strings("Finish the picked task")),
            Shortcut(keys: "⌘Z", name: strings("Undo the last change")),
            Shortcut(keys: "⌥⌘N", name: strings("Note for the picked task")),
            Shortcut(keys: "⌥⌘S", name: strings("Sort by due date")),
            Shortcut(keys: "⌥⌘C", name: strings("Copy the task list")),
            Shortcut(keys: "⌘↩", name: strings("Add the task and start focus")),
            Shortcut(keys: "⌘[  ⌘]", name: strings("Turn the chart by 7 days")),
            Shortcut(keys: "⌘,", name: strings("Open the settings"))
        ]
    }

    private var note: String {
        preferences.usesGlobalShortcut
            ? strings("The first two work in any app. Press one to change it.")
            : strings("They work while the timer is open")
    }

    var body: some View {
        FoldingSection(title: strings("Keyboard shortcuts"), isOpen: $isOpen) {
            VStack(spacing: 4) {
                if preferences.usesGlobalShortcut {
                    globalRow(.timer, strings("Start or pause from any app"))
                    globalRow(.task, strings("Add a task from any app"))
                    if let problem {
                        Text(problem)
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                ForEach(shortcuts, id: \.keys) { shortcut in
                    HStack {
                        Text(shortcut.name)
                        Spacer()
                        Text(shortcut.keys)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 6)
            .onDisappear(perform: recording.stop)
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                recording.stop()
            }
        }
    }

    private var problem: String? {
        switch recording.problem {
        case .tooFewKeys: return strings("Hold two of ⌃⌥⇧⌘, with ⌃ or ⌘")
        case .usedInTheApp: return strings("This app already uses these keys")
        case nil: return nil
        }
    }

    private func globalRow(_ shortcut: GlobalShortcut, _ name: String) -> some View {
        GlobalShortcutRow(shortcut: shortcut, name: name, preferences: preferences, recording: recording)
    }
}
