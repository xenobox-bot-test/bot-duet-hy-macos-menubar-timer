import AppKit
import PomodoroCore
import SwiftUI

@MainActor
@Observable
final class ShortcutRecording {
    enum Problem {
        case tooFewKeys
        case usedInTheApp
    }

    private(set) var target: GlobalShortcut?
    private(set) var problem: Problem?
    @ObservationIgnored private let preferences: AppPreferences
    @ObservationIgnored private var monitor: Any?

    init(preferences: AppPreferences) {
        self.preferences = preferences
    }

    func toggle(_ shortcut: GlobalShortcut) {
        let isStarting = target != shortcut
        stop()
        guard isStarting else { return }
        target = shortcut
        preferences.pauseGlobalShortcuts(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = Int(event.keyCode)
            let modifiers = ShortcutKeys.Modifiers(event.modifierFlags)
            let characters = event.characters(byApplyingModifiers: .command) ?? event.charactersIgnoringModifiers ?? ""
            let isRecorded = MainActor.assumeIsolated {
                guard let self, self.target != nil else { return false }
                self.press(keyCode, modifiers, characters)
                return true
            }
            return isRecorded ? nil : event
        }
    }

    func press(_ keyCode: Int, _ modifiers: ShortcutKeys.Modifiers, _ characters: String) {
        guard let target else { return }
        if keyCode == 53 { return stop() }
        guard let keys = ShortcutKeys(keyCode: keyCode, modifiers: modifiers, characters: characters) else {
            problem = .tooFewKeys
            return
        }
        let others = GlobalShortcut.allCases.filter { $0 != target }.map { preferences.keys(for: $0) }
        guard !keys.isUsedInTheApp, !others.contains(where: { keys.hasSameKeys(as: $0) }) else {
            problem = .usedInTheApp
            return
        }
        preferences.setKeys(keys, for: target)
        stop()
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        problem = nil
        guard target != nil else { return }
        target = nil
        preferences.pauseGlobalShortcuts(false)
    }
}

extension ShortcutKeys.Modifiers {
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.control) { insert(.control) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.command) { insert(.command) }
    }
}

struct GlobalShortcutRow: View {
    @Environment(\.strings) private var strings
    let shortcut: GlobalShortcut
    let name: String
    let preferences: AppPreferences
    let recording: ShortcutRecording

    var body: some View {
        let keys = preferences.keys(for: shortcut)
        let isRecording = recording.target == shortcut
        HStack(spacing: 4) {
            Text(name)
                .accessibilityHidden(true)
            Spacer()
            if keys != shortcut.usualKeys, !isRecording {
                Button {
                    preferences.setKeys(shortcut.usualKeys, for: shortcut)
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(.borderless)
                .disabled(isTaken(shortcut.usualKeys))
                .help(strings("Use \(shortcut.usualKeys.text) again"))
                .accessibilityLabel(strings("Use \(shortcut.usualKeys.text) again"))
            }
            Button(isRecording ? strings("Press new keys") : keys.text) { recording.toggle(shortcut) }
                .controlSize(.small)
                .help(strings("Change the keys"))
                .accessibilityLabel(name)
                .accessibilityValue(isRecording ? strings("Press new keys") : keys.text)
        }
    }

    private func isTaken(_ keys: ShortcutKeys) -> Bool {
        GlobalShortcut.allCases.contains { $0 != shortcut && preferences.keys(for: $0).hasSameKeys(as: keys) }
    }
}
