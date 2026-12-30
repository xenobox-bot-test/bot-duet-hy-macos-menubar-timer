import AppKit
import PomodoroCore

struct MenuAction: Identifiable {
    let title: String
    var isEnabled = true
    var isOn = false
    var choices: [MenuAction] = []
    let run: @MainActor () -> Void
    var id: String { title }
}

@MainActor
enum SmallTimerMenu {
    static let step = 5
    static let longestTitle = 40
    static let mostTasks = 9

    static func actions(
        controller: TimerController,
        tracker: Tracker,
        preferences: AppPreferences,
        strings: Strings
    ) -> [MenuAction] {
        let isLarge = preferences.showsLargeFloatingTimer
        return sharedActions(controller: controller, tracker: tracker, strings: strings) + [
            MenuAction(title: isLarge ? strings("Back to the usual size") : strings("Make it larger")) {
                preferences.setShowsLargeFloatingTimer(!isLarge)
            },
            MenuAction(title: strings("Hide the small timer")) { preferences.setShowsFloatingTimer(false) }
        ]
    }

    static func sharedActions(controller: TimerController, tracker: Tracker, strings: Strings) -> [MenuAction] {
        var actions = [
            MenuAction(
                title: strings("Extend by \(step) minutes"),
                isEnabled: controller.canChangeLength(byMinutes: step)
            ) { controller.changeLength(byMinutes: step) },
            MenuAction(title: strings("Skip to the next phase"), run: controller.skip)
        ]
        if controller.canPostponeBreak {
            let title = strings("\(TimerController.postponedMinutes) more minutes of focus")
            actions.insert(MenuAction(title: title, run: controller.postponeBreak), at: 0)
        }
        if controller.timer.phase == .focus, controller.timer.status != .idle {
            let title = tracker.data.interruptions.map { strings("Count an interruption (\($0) so far)") }
                ?? strings("Count an interruption")
            actions.append(MenuAction(title: title, run: tracker.countInterruption))
            if tracker.data.interruptions != nil {
                actions.append(MenuAction(title: strings("Take back 1 interruption"), run: tracker.takeBackInterruption))
            }
        }
        if controller.timer.phase == .focus, let task = tracker.activeTask {
            if let step = task.nextStep {
                let title = shortened(step.title)
                actions.append(MenuAction(title: strings("Mark \(title) as done")) { tracker.toggleStep(step.id, for: task.id) })
            }
            let title = shortened(task.title)
            actions.append(MenuAction(title: strings("Finish \(title)")) { tracker.toggleDone(task.id) })
        }
        let tasks = tracker.openTasks.prefix(mostTasks)
        if tasks.contains(where: { $0.id != tracker.data.activeTaskID }) {
            let choices = tasks.map { task in
                MenuAction(title: shortened(task.title), isOn: task.id == tracker.data.activeTaskID) {
                    if task.id != tracker.data.activeTaskID { tracker.selectTask(task.id) }
                }
            }
            actions.append(MenuAction(title: strings("Pick a task"), choices: choices) {})
        }
        return actions
    }

    private static func shortened(_ title: String) -> String {
        title.count > longestTitle ? String(title.prefix(longestTitle)) + "…" : title
    }
}

final class ActionMenu: NSMenu {
    init(_ actions: [MenuAction]) {
        super.init(title: "")
        autoenablesItems = false
        items = actions.map { ActionItem($0) }
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("not made from a file") }
}

private final class ActionItem: NSMenuItem {
    private let run: @MainActor () -> Void

    init(_ action: MenuAction) {
        run = action.run
        let opensMenu = !action.choices.isEmpty
        super.init(title: action.title, action: opensMenu ? nil : #selector(choose), keyEquivalent: "")
        isEnabled = action.isEnabled
        state = action.isOn ? .on : .off
        if opensMenu { submenu = ActionMenu(action.choices) } else { target = self }
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("not made from a file") }

    @MainActor @objc private func choose() { run() }
}
