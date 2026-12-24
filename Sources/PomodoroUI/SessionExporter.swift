import AppKit
import PomodoroCore
import UniformTypeIdentifiers

@MainActor
enum SessionExporter {
    static func run(_ data: TrackerData, strings: Strings) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = strings("Pomodoro sessions") + ".csv"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SessionCSV.fileContents(from: data).write(to: url, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
