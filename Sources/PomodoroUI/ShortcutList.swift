import PomodoroCore
import SwiftUI

struct ShortcutList: View {
    @Environment(\.strings) private var strings
    let preferences: AppPreferences
    @State private var isOpen: Bool

    init(preferences: AppPreferences, isOpen: Bool = false) {
        self.preferences = preferences
        _isOpen = State(initialValue: isOpen)
    }

    private struct Shortcut {
        let keys: String
        let name: String
    }

    private var shortcuts: [Shortcut] {
        var list: [Shortcut] = [
            Shortcut(keys: "⌘P", name: strings("Start or pause")),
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
        if preferences.usesGlobalShortcut {
            list.insert(Shortcut(keys: "⌃⌥⌘P", name: strings("Start or pause from any app")), at: 1)
            list.insert(Shortcut(keys: "⌃⌥⌘N", name: strings("Add a task from any app")), at: 2)
        }
        return list
    }

    private var note: String {
        preferences.usesGlobalShortcut
            ? strings("Only the ⌃⌥⌘ ones work while the timer is closed")
            : strings("They work while the timer is open")
    }

    var body: some View {
        FoldingSection(title: strings("Keyboard shortcuts"), isOpen: $isOpen) {
            VStack(spacing: 4) {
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
        }
    }
}
