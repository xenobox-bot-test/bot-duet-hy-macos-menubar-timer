import AppKit
import OSLog
import PomodoroCore

@MainActor
public final class MenuBarMenu: NSObject {
    enum Click {
        case menu
        case startOrPause
    }

    private static let gap: CGFloat = 5
    private static let log = Logger(subsystem: "PomodoroBar", category: "menu bar icon")

    private let controller: TimerController
    private let tracker: Tracker
    private let goal: DailyGoal
    private let strings: Strings
    private let locale: Locale
    private let timeZone: TimeZone
    private let addTask: @MainActor () -> Void
    private let openSettings: @MainActor () -> Void
    private var monitor: Any?
    private weak var popoverTarget: AnyObject?
    private var popoverAction: Selector?
    var heldKeys: () -> NSEvent.ModifierFlags = { NSEvent.modifierFlags }

    public init(
        controller: TimerController,
        tracker: Tracker,
        goal: DailyGoal,
        strings: Strings = .main,
        locale: Locale = .autoupdatingCurrent,
        timeZone: TimeZone = .autoupdatingCurrent,
        addTask: @escaping @MainActor () -> Void,
        openSettings: @escaping @MainActor () -> Void
    ) {
        self.controller = controller
        self.tracker = tracker
        self.goal = goal
        self.strings = strings
        self.locale = locale
        self.timeZone = timeZone
        self.addTask = addTask
        self.openSettings = openSettings
    }

    public func start() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { [weak self] event in
            guard let self, let button = Self.button(under: event) else { return event }
            Self.log.notice("event \(event.type.rawValue), keys \(event.modifierFlags.rawValue), held \(self.heldKeys().rawValue)")
            guard let click = Self.click(for: event) else { return event }
            self.run(click, on: button)
            return nil
        }
    }

    public func update() {
        guard let button = NSApplication.shared.windows.lazy.compactMap({ $0.contentView.flatMap { Self.button(in: $0) } }).first else { return }
        takeOver(button)
    }

    func takeOver(_ button: NSStatusBarButton) {
        guard button.target !== self, let action = button.action else { return }
        popoverTarget = button.target
        popoverAction = action
        button.target = self
        button.action = #selector(press)
        Self.log.notice("took over \(NSStringFromSelector(action), privacy: .public)")
    }

    @objc private func press(_ button: NSStatusBarButton) {
        let keys = heldKeys()
        Self.log.notice("press, held \(keys.rawValue)")
        if let click = Self.click(holding: keys) {
            run(click, on: button)
        } else if let popoverAction {
            NSApplication.shared.sendAction(popoverAction, to: popoverTarget, from: button)
        }
    }

    private func run(_ click: Click, on button: NSStatusBarButton) {
        switch click {
        case .menu: Task { self.open(under: button) }
        case .startOrPause: controller.toggle()
        }
    }

    static func click(for event: NSEvent) -> Click? {
        event.type == .rightMouseDown ? .menu : click(holding: event.modifierFlags)
    }

    private static func click(holding keys: NSEvent.ModifierFlags) -> Click? {
        if keys.contains(.control) { return .menu }
        return keys.contains(.option) ? .startOrPause : nil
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
