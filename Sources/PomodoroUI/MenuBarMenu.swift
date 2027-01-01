import AppKit
import PomodoroCore

@MainActor
public final class MenuBarMenu {
    enum Click {
        case menu
        case startOrPause
    }

    private static let gap: CGFloat = 5

    private let controller: TimerController
    private let tracker: Tracker
    private let goal: DailyGoal
    private let strings: Strings
    private let locale: Locale
    private let timeZone: TimeZone
    private let addTask: @MainActor () -> Void
    private let openWindow: @MainActor () -> Void
    private let openSettings: @MainActor () -> Void
    private var monitor: Any?

    public init(
        controller: TimerController,
        tracker: Tracker,
        goal: DailyGoal,
        strings: Strings = .main,
        locale: Locale = .autoupdatingCurrent,
        timeZone: TimeZone = .autoupdatingCurrent,
        addTask: @escaping @MainActor () -> Void,
        openWindow: @escaping @MainActor () -> Void,
        openSettings: @escaping @MainActor () -> Void
    ) {
        self.controller = controller
        self.tracker = tracker
        self.goal = goal
        self.strings = strings
        self.locale = locale
        self.timeZone = timeZone
        self.addTask = addTask
        self.openWindow = openWindow
        self.openSettings = openSettings
    }

    public func start() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { [weak self] event in
            guard let self, let click = Self.click(for: event), let button = Self.button(under: event) else { return event }
            switch click {
            case .menu: Task { self.open(under: button) }
            case .startOrPause: self.controller.toggle()
            }
            return nil
        }
    }

    static func click(for event: NSEvent) -> Click? {
        if event.type == .rightMouseDown || event.modifierFlags.contains(.control) { return .menu }
        return event.modifierFlags.contains(.option) ? .startOrPause : nil
    }

    static func button(under event: NSEvent) -> NSStatusBarButton? {
        event.window?.contentView.flatMap { button(in: $0) }
    }

    var actions: [MenuAction] {
        let timer = MenuAction(title: controller.timer.isRunning ? strings("Pause") : strings("Start"), run: controller.toggle)
        return facts.map { MenuAction(title: $0, isEnabled: false) {} } + [timer]
            + SmallTimerMenu.sharedActions(controller: controller, tracker: tracker, strings: strings)
            + [
                MenuAction(title: strings("Add a task"), run: addTask),
                MenuAction(title: strings("Open in a window"), run: openWindow),
                MenuAction(title: strings("Settings"), run: openSettings),
                MenuAction(title: strings("Quit")) { NSApplication.shared.terminate(nil) }
            ]
    }

    private var facts: [String] {
        let time = [
            controller.timer.phase.title(in: strings),
            strings("\(controller.minutesLeft) min"),
            controller.timer.isPaused ? strings("Paused") : controller.postponedUntil.map(breakStart) ?? controller.timer.endsAt.map(until)
        ]
        let today = BreakSummary(tracker: tracker, goal: goal, now: controller.now, in: strings).today
        return [time.compactMap { $0 }.joined(separator: " · "), today.map { strings("Today: \($0)") }].compactMap { $0 }
    }

    private func until(_ end: Date) -> String {
        let time = clock(end)
        return strings("Until \(time)")
    }

    private func breakStart(_ start: Date) -> String {
        let time = clock(start)
        return strings("Break at \(time)")
    }

    private func clock(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone))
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
