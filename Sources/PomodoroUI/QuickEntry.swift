import AppKit
import PomodoroCore
import SwiftUI

@MainActor
public final class QuickEntry {
    private let tracker: Tracker
    private let controller: TimerController
    private(set) var panel: NSPanel?
    private var resignObserver: NSObjectProtocol?

    public init(tracker: Tracker, controller: TimerController) {
        self.tracker = tracker
        self.controller = controller
    }

    public func toggle() {
        if panel == nil { open() } else { close() }
    }

    public func show() {
        if panel == nil { open() }
    }

    private func open() {
        let content = NSHostingView(rootView: QuickEntryView(tracker: tracker, controller: controller) { [weak self] in
            self?.close()
        })
        let panel = KeyPanel(
            contentRect: NSRect(origin: .zero, size: content.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel],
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
        panel.makeKeyAndOrderFront(nil)
        focusField()
        Task { focusField() }
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    private func focusField() {
        guard let panel, !(panel.firstResponder is NSTextView) else { return }
        panel.contentView?.layoutSubtreeIfNeeded()
        if let content = panel.contentView, let field = Self.field(in: content) { panel.makeFirstResponder(field) }
    }

    private static func field(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        for subview in view.subviews {
            if let found = field(in: subview) { return found }
        }
        return nil
    }

    private func close() {
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        let closing = panel
        panel = nil
        closing?.close()
    }
}

class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

struct QuickEntryView: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let tracker: Tracker
    let controller: TimerController
    var today = DueDay(.now)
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
                    .onChange(of: title) { _, text in addPastedLines(text) }
                    .onExitCommand(perform: close)
                    .accessibilityLabel(strings("Add a task"))
                Button(action: addAndStart) {
                    Image(systemName: "play.fill")
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(TypedTask(title) == nil)
                .help(strings("Add this task and start focus (⌘Return)"))
                .accessibilityLabel(strings("Add this task and start focus"))
                Button(strings("Add"), action: add)
                    .disabled(TypedTask(title) == nil)
            }
            Text(strings("/3 plans 3 sessions, /50m sets the length, @fri the due date"))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .hidden()
                .overlay(alignment: .leading) { help }
                .font(.caption)
        }
        .padding(14)
        .frame(width: 380)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .onAppear { isFocused = true }
    }

    @ViewBuilder private var help: some View {
        let names = TagCompletion.names(finishing: title, in: tracker.data.tasks)
        if names.isEmpty {
            Text(
                TypedTask(title, today: today)?.details(today: today, locale: locale, in: strings)
                    ?? strings("/3 plans 3 sessions, /50m sets the length, @fri the due date")
            )
            .lineLimit(1)
            .foregroundStyle(.secondary)
        } else {
            TagChoices(names: names, text: $title)
        }
    }

    private func addPastedLines(_ text: String) {
        guard text.contains(where: \.isNewline) else { return }
        let tasks = TaskLines.tasks(in: text)
        if tasks.count > 1 || tasks.first?.note != nil {
            tracker.addTasks(tasks)
            close()
        } else {
            title = tasks.first?.title ?? ""
        }
    }

    private func add() {
        if tracker.addTask(titled: title) != nil { close() }
    }

    private func addAndStart() {
        guard let task = tracker.addTask(titled: title) else { return }
        tracker.startFocus(on: task.id, with: controller)
        close()
    }
}
