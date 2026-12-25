import AppKit
import PomodoroCore
import UniformTypeIdentifiers

@MainActor
enum BackupPanels {
    static func save(_ backup: BackupManager, strings: Strings) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        let day = Date().formatted(Date.ISO8601FormatStyle(timeZone: .autoupdatingCurrent).year().month().day())
        panel.nameFieldStringValue = "\(strings("Pomodoro backup")) \(day).json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        show(strings) { try backup.currentBackup().fileContents().write(to: url, options: .atomic) }
    }

    static func restore(_ backup: BackupManager, strings: Strings) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        show(strings) {
            let preview = try backup.preview(of: Data(contentsOf: url))
            guard confirmation(of: preview, strings: strings).runModal() == .alertFirstButtonReturn else { return }
            if !preview.isUnchanged { try backup.restore(preview.backup) }
        }
    }

    static func undo(_ backup: BackupManager, strings: Strings) {
        show(strings) { try backup.undoRestore() }
    }

    static func confirmation(of preview: RestorePreview, strings: Strings) -> NSAlert {
        let alert = NSAlert()
        if preview.isUnchanged {
            alert.messageText = strings("This backup is the same as what you have now.")
            return alert
        }
        alert.messageText = strings("Restore this backup?")
        alert.informativeText = preview.summary(in: strings).joined(separator: "\n")
        alert.addButton(withTitle: strings("Restore"))
        alert.addButton(withTitle: strings("Cancel")).keyEquivalent = "\u{1b}"
        return alert
    }

    static func failure(_ error: Error, strings: Strings) -> NSAlert {
        guard let error = error as? BackupError else { return NSAlert(error: error) }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = error.message(in: strings)
        return alert
    }

    private static func show(_ strings: Strings, _ work: () throws -> Void) {
        do {
            try work()
        } catch {
            failure(error, strings: strings).runModal()
        }
    }
}
