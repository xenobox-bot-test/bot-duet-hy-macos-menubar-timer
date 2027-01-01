import Foundation

@MainActor
public final class AppModel {
    public nonisolated static let moreMinutes = 5
    static let reminderMinutes = 5
    static let pausedReminderMinutes = 10
    static let longestReminderDelay: TimeInterval = 300

    public let controller: TimerController
    public let tracker: Tracker
    private let postAlert: (SessionAlert) -> Void
    private let setKeepAwake: (Bool) -> Void
    private let remindsAfterBreak: () -> Bool
    private let remindsWhenPaused: () -> Bool
    private let keepsScreenOn: () -> Bool
    private let setScreenOn: (Bool) -> Void
    private let idleTime: () -> TimeInterval
    private let dueReminder: DueReminder?
    private let daySummary: DaySummary?
    private var isScreenKeptOn = false
    private var missedStart: StartOffer?
    private var isWaitingForResume = false

    public init(
        controller: TimerController,
        tracker: Tracker,
        saveTimer: @escaping (PomodoroTimer) -> Void,
        postAlert: @escaping (SessionAlert) -> Void,
        setKeepAwake: @escaping (Bool) -> Void,
        warnsBeforeEnd: @escaping () -> Bool = { false },
        remindsAfterBreak: @escaping () -> Bool = { false },
        remindsWhenPaused: @escaping () -> Bool = { false },
        dailyGoal: @escaping () -> Int = { 0 },
        keepsScreenOn: @escaping () -> Bool = { false },
        setScreenOn: @escaping (Bool) -> Void = { _ in },
        idleTime: @escaping () -> TimeInterval = { 0 },
        dueReminder: DueReminder? = nil,
        daySummary: DaySummary? = nil
    ) {
        self.controller = controller
        self.tracker = tracker
        self.postAlert = postAlert
        self.setKeepAwake = setKeepAwake
        self.remindsAfterBreak = remindsAfterBreak
        self.remindsWhenPaused = remindsWhenPaused
        self.keepsScreenOn = keepsScreenOn
        self.setScreenOn = setScreenOn
        self.idleTime = idleTime
        self.dueReminder = dueReminder
        self.daySummary = daySummary
        controller.onTimerChange = saveTimer
        controller.onPhaseStart = { if $0 == .focus { tracker.beginFocus() } }
        controller.onRunningChange = { [weak self, unowned controller] isRunning in
            let waits = !isRunning && controller.timer.phase == .focus && controller.timer.isPaused && remindsWhenPaused()
            self?.isWaitingForResume = waits
            setKeepAwake(isRunning || waits)
        }
        controller.onPostponeChange = { [unowned controller] in setKeepAwake($0 || controller.timer.isRunning) }
        controller.onPostponedBreak = { [unowned controller] in
            FocusOvertime(controller: controller, tracker: tracker)?.add()
            postAlert(SessionAlert(completed: .focus, next: controller.timer.phase, nextHasStarted: true))
        }
        controller.onUnfinishedFocus = tracker.offerUnfinishedFocus
        controller.onFocusEndingSoon = { [unowned controller] in
            guard warnsBeforeEnd() else { return }
            postAlert(SessionAlert(
                focusEndingSoonOn: tracker.activeTask?.title,
                offersMoreTime: controller.canChangeLength(byMinutes: Self.moreMinutes)
            ))
        }
        controller.onCompletion = { [weak self, unowned controller] completion in
            tracker.record(completion)
            let next = controller.timer
            let offer = next.isRunning ? nil : StartOffer(phase: next.phase, madeAt: completion.endedAt)
            postAlert(SessionAlert(
                completed: completion.phase,
                next: next.phase,
                taskTitle: tracker.activeTask?.title,
                nextHasStarted: next.isRunning,
                startOffer: offer,
                reachedGoal: Self.goal(dailyGoal(), reachedWith: completion, in: tracker.data.sessions)
            ))
            self?.waitForStart(after: completion, offer)
        }
        tracker.onChange = { [weak controller, weak tracker] in
            controller?.setFocusLength(tracker?.activeTask?.focusLength)
        }
        tracker.onFocusTaskChange = { [weak controller] in controller?.noteTaskChange(from: $0, to: $1) }
        tracker.onChange?()
        if controller.timer.isRunning { setKeepAwake(true) }
        controller.refresh()
        tracker.reopenDailyTasks(at: controller.now)
    }

    public func accept(_ offer: StartOffer) {
        controller.refresh()
        guard
            controller.timer.status == .idle,
            controller.timer.phase == offer.phase,
            !tracker.data.sessions.contains(where: { $0.startedAt > offer.madeAt - 1 })
        else { return }
        controller.toggle()
    }

    public func addMoreTime() {
        controller.refresh()
        guard controller.isFocusEndingSoon else { return }
        controller.changeLength(byMinutes: Self.moreMinutes)
    }

    public func resumeFocus() {
        controller.refresh()
        if controller.timer.phase == .focus, controller.timer.isPaused { controller.toggle() }
    }

    public func open(_ url: URL) {
        switch AppLink(url) {
        case .start: controller.startFocus()
        case .pause: controller.pauseFocus()
        case .add(let title): tracker.addTask(titled: title)
        case nil: break
        }
    }

    public func tick() {
        controller.refresh()
        controller.noteIdleTime(idleTime())
        tracker.reopenDailyTasks(at: controller.now)
        remindOfMissedStart()
        remindOfPause()
        if let alert = dueReminder?.alert(for: tracker, at: controller.now) { postAlert(alert) }
        if let alert = daySummary?.alert(for: tracker, timer: controller.timer, at: controller.now) { postAlert(alert) }
        updateScreen()
        tracker.retryFailedSave(at: controller.now)
    }

    private func updateScreen() {
        let timer = controller.timer
        let keepsOn = timer.isRunning && timer.phase == .focus && keepsScreenOn()
        guard keepsOn != isScreenKeptOn else { return }
        isScreenKeptOn = keepsOn
        setScreenOn(keepsOn)
    }

    private static func goal(
        _ goal: Int,
        reachedWith completion: PomodoroTimer.Completion,
        in sessions: [SessionRecord]
    ) -> Int? {
        guard goal > 0, completion.phase == .focus else { return nil }
        return DailyStatistics(sessions: sessions, day: completion.endedAt).focusCount == goal ? goal : nil
    }

    private func waitForStart(after completion: PomodoroTimer.Completion, _ offer: StartOffer?) {
        guard completion.phase.isBreak, let offer, remindsAfterBreak() else { return }
        missedStart = offer
        setKeepAwake(true)
    }

    private func remindOfPause() {
        guard isWaitingForResume else { return }
        let since = controller.timer.phase == .focus && remindsWhenPaused() ? controller.pausedSince : nil
        let late = since.map { controller.now.timeIntervalSince($0) - TimeInterval(Self.pausedReminderMinutes * 60) }
        if let late, late < 0 { return }
        isWaitingForResume = false
        if !controller.timer.isRunning, missedStart == nil { setKeepAwake(false) }
        guard let late, late <= Self.longestReminderDelay else { return }
        postAlert(SessionAlert(focusPausedFor: Self.pausedReminderMinutes, taskTitle: tracker.activeTask?.title))
    }

    private func remindOfMissedStart() {
        guard let offer = missedStart else { return }
        let timer = controller.timer
        let late = controller.now.timeIntervalSince(offer.madeAt) - TimeInterval(Self.reminderMinutes * 60)
        let isWaiting = timer.status == .idle && timer.phase == offer.phase && remindsAfterBreak()
        if isWaiting, late < 0 { return }
        missedStart = nil
        if !timer.isRunning { setKeepAwake(false) }
        guard isWaiting, late <= Self.longestReminderDelay else { return }
        postAlert(SessionAlert(
            minutesSinceBreak: Self.reminderMinutes,
            taskTitle: tracker.activeTask?.title,
            startOffer: offer
        ))
    }
}
