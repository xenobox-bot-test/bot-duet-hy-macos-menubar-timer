import AppKit
import PomodoroCore
import SwiftUI

@MainActor
public final class QuickEntry {
    private let tracker: Tracker
    private(set) var panel: NSPanel?
    private var resignObserver: NSObjectProtocol?
    private var previousApp: NSRunningApplication?

    public init(tracker: Tracker) {
        self.tracker = tracker
    }

    public func toggle() {
        if panel == nil { open() } else { closeAndGoBack() }
    }

    private func closeAndGoBack() {
        close()
        guard let previousApp, previousApp != .current else { return }
        NSApplication.shared.yieldActivation(to: previousApp)
        previousApp.activate(from: .current)
    }

    private func open() {
        let content = NSHostingView(rootView: QuickEntryView(tracker: tracker) { [weak self] in self?.closeAndGoBack() })
        let panel = KeyPanel(
            contentRect: NSRect(origin: .zero, size: content.fittingSize),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        panel.contentView = content
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        if let area = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(
                x: area.midX - panel.frame.width / 2,
                y: area.minY + area.height * 0.7
            ))
        }
        self.panel = panel
        previousApp = NSWorkspace.shared.frontmostApplication
        NSApplication.shared.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    private func close() {
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        let closing = panel
        panel = nil
        closing?.close()
    }
}

private final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

struct QuickEntryView: View {
    @Environment(\.strings) private var strings
    let tracker: Tracker
    @State var title = ""
    let close: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                TextField(strings("Add a task"), text: $title)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($isFocused)
                    .onSubmit(add)
                    .onExitCommand(perform: close)
                    .accessibilityLabel(strings("Add a task"))
                Button(strings("Add"), action: add)
                    .disabled(TypedTask(title) == nil)
            }
            Text(strings("/3 plans 3 sessions, @fri sets the due date"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: 380)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .onAppear { isFocused = true }
    }

    private func add() {
        if tracker.addTask(titled: title) != nil { close() }
    }
}
