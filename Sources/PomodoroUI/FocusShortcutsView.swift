import AppKit
import PomodoroCore
import SwiftUI

struct FocusShortcutsView: View {
    @Environment(\.strings) private var strings
    private let shortcuts: FocusShortcuts
    @State private var isOpen: Bool

    init(shortcuts: FocusShortcuts, isOpen: Bool = false) {
        self.shortcuts = shortcuts
        _isOpen = State(initialValue: isOpen)
    }

    private var title: String {
        let names = FocusShortcuts.Moment.allCases.compactMap { shortcuts.name(for: $0) }
        return names.isEmpty ? strings("Run shortcuts") : strings("Run shortcuts: \(names.count) on")
    }

    private var problem: String? {
        switch shortcuts.problem {
        case .unreadableList: return strings("The Shortcuts app did not answer")
        case .failed(let name): return strings("Could not run \(name)")
        case nil: return nil
        }
    }

    var body: some View {
        FoldingSection(title: title, isOpen: $isOpen) {
            VStack(alignment: .leading, spacing: 8) {
                picker(strings("When focus starts"), for: .start)
                picker(strings("When focus stops or pauses"), for: .stop)
                if let problem {
                    Text(problem)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if shortcuts.available == [] {
                    Button(strings("Make one in the Shortcuts app")) {
                        URL(string: "shortcuts://").map { _ = NSWorkspace.shared.open($0) }
                    }
                    .buttonStyle(.link)
                } else {
                    Text(strings("For example, turn Do Not Disturb on and off"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
            .task { await shortcuts.refresh() }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
                Task { await shortcuts.refresh() }
            }
        }
    }

    private func picker(_ title: String, for moment: FocusShortcuts.Moment) -> some View {
        Picker(title, selection: Binding(
            get: { shortcuts.name(for: moment) },
            set: { shortcuts.choose($0, for: moment) }
        )) {
            Text(strings("None")).tag(String?.none)
            ForEach(shortcuts.choices(for: moment), id: \.self) { name in
                Text(name).tag(String?.some(name))
            }
        }
        .pickerStyle(.menu)
    }
}
