import AppKit
import PomodoroCore
import UniformTypeIdentifiers

@MainActor
enum SessionExporter {
    static func run(_ data: TrackerData, strings: Strings) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        let picker = PeriodPicker(strings: strings)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = strings("Pomodoro sessions") + ".csv"
        panel.accessoryView = picker.view
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let records = picker.period.records(from: data, endingAt: Date())
            try SessionCSV.fileContents(from: records).write(to: url, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

@MainActor
struct PeriodPicker {
    let view: NSView
    let button = NSPopUpButton()

    init(strings: Strings) {
        button.addItems(withTitles: ExportPeriod.allCases.map { $0.name(in: strings) })
        button.setAccessibilityLabel(strings("Period"))
        let row = NSStackView(views: [NSTextField(labelWithString: strings("Period")), button])
        row.edgeInsets = NSEdgeInsets(top: 12, left: 20, bottom: 12, right: 20)
        row.setFrameSize(row.fittingSize)
        view = row
    }

    var period: ExportPeriod {
        ExportPeriod.allCases[max(0, button.indexOfSelectedItem)]
    }
}
