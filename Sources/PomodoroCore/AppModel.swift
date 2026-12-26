import Foundation

@MainActor
public final class AppModel {
    public nonisolated static let moreMinutes = 5

    public let controller: TimerController
    public let tracker: Tracker

    public init(
        controller: TimerController,
        tracker: Tracker,
        saveTimer: @escaping (PomodoroTimer) -> Void,
        postAlert: @escaping (SessionAlert) -> Void,
        setKeepAwake: @escaping (Bool) -> Void,
        warnsBeforeEnd: @escaping () -> Bool = { false }
    ) {
        self.controller = controller
        self.tracker = tracker
        controller.onTimerChange = saveTimer
        controller.onPhaseStart = { if $0 == .focus { tracker.beginFocus() } }
        controller.onRunningChange = setKeepAwake
        controller.onUnfinishedFocus = tracker.offerUnfinishedFocus
        controller.onFocusEndingSoon = { [unowned controller] in
            guard warnsBeforeEnd() else { return }
            postAlert(SessionAlert(
                focusEndingSoonOn: tracker.activeTask?.title,
                offersMoreTime: controller.canChangeLength(byMinutes: Self.moreMinutes)
            ))
        }
        controller.onCompletion = { [unowned controller] completion in
            tracker.record(completion)
            let next = controller.timer
            postAlert(SessionAlert(
                completed: completion.phase,
                next: next.phase,
                taskTitle: tracker.activeTask?.title,
                nextHasStarted: next.isRunning,
                startOffer: next.isRunning ? nil : StartOffer(phase: next.phase, madeAt: completion.endedAt)
            ))
        }
        if controller.timer.isRunning { setKeepAwake(true) }
        controller.refresh()
    }

    public func accept(_ offer: StartOffer) {
        controller.refresh()
        guard
            controller.timer.status == .idle,
            controller.timer.phase == offer.phase,
            !tracker.data.sessions.contains(where: { $0.endedAt > offer.madeAt })
        else { return }
        controller.toggle()
    }

    public func addMoreTime() {
        controller.refresh()
        guard controller.isFocusEndingSoon else { return }
        controller.changeLength(byMinutes: Self.moreMinutes)
    }

    public func tick() {
        controller.refresh()
        tracker.retryFailedSave(at: controller.now)
    }
}
