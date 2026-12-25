import Foundation

@MainActor
public final class AppModel {
    public let controller: TimerController
    public let tracker: Tracker

    public init(
        controller: TimerController,
        tracker: Tracker,
        saveTimer: @escaping (PomodoroTimer) -> Void,
        postAlert: @escaping (SessionAlert) -> Void,
        setKeepAwake: @escaping (Bool) -> Void
    ) {
        self.controller = controller
        self.tracker = tracker
        controller.onTimerChange = saveTimer
        controller.onPhaseStart = { if $0 == .focus { tracker.beginFocus() } }
        controller.onRunningChange = setKeepAwake
        controller.onCompletion = { [unowned controller] completion in
            tracker.record(completion)
            postAlert(SessionAlert(
                completed: completion.phase,
                next: controller.timer.phase,
                taskTitle: tracker.activeTask?.title,
                nextHasStarted: controller.timer.isRunning
            ))
        }
        if controller.timer.isRunning { setKeepAwake(true) }
        controller.refresh()
    }

    public func tick() {
        controller.refresh()
        tracker.retryFailedSave(at: controller.now)
    }
}
