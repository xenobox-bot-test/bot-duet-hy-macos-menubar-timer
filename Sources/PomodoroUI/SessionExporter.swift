import AppKit
import PomodoroCore
import UniformTypeIdentifiers

@MainActor
enum SessionExporter {
    static func run(_ data: TrackerData, strings: Strings) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        let options = ExportOptions(strings: strings)
        let panel = NSSavePanel()
        panel.nameFieldStringValue = strings("Pomodoro sessions")
        options.onFormatChange = { [weak panel] in
            if let panel { use($0, in: panel) }
        }
        use(options.format, in: panel)
        panel.accessoryView = options.view
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let records = options.period.records(from: data, endingAt: Date())
            try options.format.fileContents(from: records, in: strings).write(to: url, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    static func use(_ format: ExportFormat, in panel: NSSavePanel) {
        let name = panel.nameFieldStringValue as NSString
        let isKnown = ExportFormat.allCases.contains { $0.fileExtension == name.pathExtension.lowercased() }
        panel.allowedContentTypes = [UTType(filenameExtension: format.fileExtension)].compactMap { $0 }
        panel.nameFieldStringValue = (isKnown ? name.deletingPathExtension : name as String) + "." + format.fileExtension
    }
}

@MainActor
final class ExportOptions: NSObject {
    let view: NSView
    let periods = NSPopUpButton()
    let formats = NSPopUpButton()
    var onFormatChange: (ExportFormat) -> Void = { _ in }

    init(strings: Strings) {
        periods.addItems(withTitles: ExportPeriod.allCases.map { $0.name(in: strings) })
        periods.setAccessibilityLabel(strings("Period"))
        formats.addItems(withTitles: ExportFormat.allCases.map { $0.name(in: strings) })
        formats.setAccessibilityLabel(strings("Format"))
        let grid = NSGridView(views: [
            [NSTextField(labelWithString: strings("Format")), formats],
            [NSTextField(labelWithString: strings("Period")), periods]
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        let box = NSStackView(views: [grid])
        box.edgeInsets = NSEdgeInsets(top: 12, left: 20, bottom: 12, right: 20)
        box.setFrameSize(box.fittingSize)
        view = box
        super.init()
        formats.target = self
        formats.action = #selector(changeFormat)
    }

    var period: ExportPeriod {
        ExportPeriod.allCases[max(0, periods.indexOfSelectedItem)]
    }

    var format: ExportFormat {
        ExportFormat.allCases[max(0, formats.indexOfSelectedItem)]
    }

    @objc private func changeFormat() {
        onFormatChange(format)
    }
}
