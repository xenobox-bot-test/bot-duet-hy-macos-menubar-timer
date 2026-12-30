import AppKit
import PomodoroCore

@MainActor
public final class MenuBarMenu {
    private static let gap: CGFloat = 5

    private let controller: TimerController
    private let tracker: Tracker
    private let strings: Strings
    private let addTask: @MainActor () -> Void
    private let openSettings: @MainActor () -> Void
    private var monitor: Any?

    public init(
        controller: TimerController,
        tracker: Tracker,
        strings: Strings = .main,
        addTask: @escaping @MainActor () -> Void,
        openSettings: @escaping @MainActor () -> Void
    ) {
        self.controller = controller
        self.tracker = tracker
        self.strings = strings
        self.addTask = addTask
        self.openSettings = openSettings
    }

    public func start() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { [weak self] event in
            guard let self, let button = Self.button(for: event) else { return event }
            Task { self.open(under: button) }
            return nil
        }
    }

    static func button(for event: NSEvent) -> NSStatusBarButton? {
        guard event.type == .rightMouseDown || event.modifierFlags.contains(.control) else { return nil }
        return event.window?.contentView.flatMap { button(in: $0) }
    }

    var actions: [MenuAction] {
        let timer = MenuAction(title: controller.timer.isRunning ? strings("Pause") : strings("Start"), run: controller.toggle)
        return [timer]
            + SmallTimerMenu.sharedActions(controller: controller, tracker: tracker, strings: strings)
            + [
                MenuAction(title: strings("Add a task"), run: addTask),
                MenuAction(title: strings("Settings"), run: openSettings),
                MenuAction(title: strings("Quit")) { NSApplication.shared.terminate(nil) }
            ]
    }

    private func open(under button: NSStatusBarButton) {
        let edge = button.isFlipped ? button.bounds.maxY + Self.gap : button.bounds.minY - Self.gap
        ActionMenu(actions).popUp(positioning: nil, at: NSPoint(x: button.bounds.minX, y: edge), in: button)
    }

    private static func button(in view: NSView) -> NSStatusBarButton? {
        if let button = view as? NSStatusBarButton { return button }
        return view.subviews.lazy.compactMap { button(in: $0) }.first
    }
}
