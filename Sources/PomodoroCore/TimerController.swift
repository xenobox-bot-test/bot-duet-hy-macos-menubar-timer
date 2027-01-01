import Foundation
import Observation

@MainActor
@Observable
public final class TimerController {
    static let warningTime: TimeInterval = 60
    static let longestWait = 60
    static let longestPauseShown: TimeInterval = 12 * 3600
    static let shortestAwayTime: TimeInterval = 5 * 60
    static let longestPostponeOffer: TimeInterval = 60
    static let longestStartDelay: TimeInterval = 60
    public nonisolated static let postponedMinutes = 5

    public private(set) var timer: PomodoroTimer {
        didSet {
            if oldValue != timer { onTimerChange?(timer) }
            if oldValue.isRunning != timer.isRunning { onRunningChange?(timer.isRunning) }
            if postponedUntil != nil, timer.status != .idle || !timer.phase.isBreak { postponedUntil = nil }
            if focusSplit != nil, timer.status == .idle || timer.phase != .focus { focusSplit = nil }
        }
    }
    private var focusSplit: FocusSplit?
    public private(set) var now: Date
    public private(set) var lastCompletion: PomodoroTimer.Completion?
    public private(set) var stoppedFocus: PomodoroTimer?
    public private(set) var postponedUntil: Date? {
        didSet {
            if (oldValue == nil) != (postponedUntil == nil) { onPostponeChange?(postponedUntil != nil) }
        }
    }
    private var awayTime: TimeInterval = 0

    @ObservationIgnored public var onTimerChange: ((PomodoroTimer) -> Void)?
    @ObservationIgnored public var onPhaseStart: ((SessionPhase) -> Void)?
    @ObservationIgnored public var onRunningChange: ((Bool) -> Void)?
    @ObservationIgnored public var onCompletion: ((PomodoroTimer.Completion) -> Void)?
    @ObservationIgnored public var onUnfinishedFocus: ((PomodoroTimer.Completion) -> Void)?
    @ObservationIgnored public var onFocusEndingSoon: (() -> Void)?
    @ObservationIgnored var onPostponeChange: ((Bool) -> Void)?
    @ObservationIgnored var onPostponedBreak: (() -> Void)?
    @ObservationIgnored private var pausedAt: Date?
    @ObservationIgnored private var idleTime: TimeInterval = 0
    @ObservationIgnored private let timeSource: TimeSource
    @ObservationIgnored private var lastUptime: TimeInterval

    public init(
        configuration: TimerConfiguration = .standard,
        savedTimer: PomodoroTimer? = nil,
        timeSource: TimeSource = .system()
    ) {
        let now = timeSource.date()
        self.timer = savedTimer?.restored(with: configuration, at: now)
            ?? PomodoroTimer(configuration: configuration)
        self.timeSource = timeSource
        self.now = now
        self.lastUptime = timeSource.uptime()
    }

    public var remainingText: String {
        RemainingTimeFormatter.string(from: timer.remaining(at: now))
    }

    public var minutesLeft: Int {
        RemainingTimeFormatter.minutes(from: timer.remaining(at: now))
    }

    public func spokenRemaining(locale: Locale) -> String {
        RemainingTimeFormatter.spokenString(from: timer.remaining(at: now), locale: locale)
    }

    public var progress: Double {
        1 - timer.remaining(at: now) / timer.phaseDuration
    }

    public var minutesWaiting: Int? {
        guard
            timer.status == .idle,
            let lastCompletion,
            lastCompletion.phase.isBreak != timer.phase.isBreak
        else { return nil }
        let minutes = Int(now.timeIntervalSince(lastCompletion.endedAt) / 60)
        return (1...Self.longestWait).contains(minutes) ? minutes : nil
    }

    public var pausedSince: Date? {
        guard case .paused = timer.status, let pausedAt else { return nil }
        let length = now.timeIntervalSince(pausedAt)
        return (0...Self.longestPauseShown).contains(length) ? pausedAt : nil
    }

    public var minutesAway: Int? {
        guard timer.phase == .focus, timer.isRunning, awayTime >= Self.shortestAwayTime else { return nil }
        return Int(awayTime / 60)
    }

    public func takeOutAwayTime() {
        refresh()
        guard minutesAway != nil else { return }
        timer.shiftEnd(by: min(awayTime, elapsed))
        awayTime = 0
    }

    public func keepAwayTime() {
        awayTime = 0
    }

    public var offeredSplit: FocusSplit? {
        guard let focusSplit, focusSplit.fits(timer, elapsed: elapsed) else { return nil }
        return focusSplit
    }

    public func dismissSplit() {
        focusSplit = nil
    }

    func noteTaskChange(from old: UUID?, to new: UUID?) {
        if let split = offeredSplit {
            if split.taskID == new { focusSplit = nil }
            return
        }
        guard let old, let part = unfinishedFocus else { return }
        let split = FocusSplit(taskID: old, part: part)
        if split.fits(timer, elapsed: elapsed) { focusSplit = split }
    }

    func takeOutSplit() -> FocusSplit? {
        refresh()
        guard let split = offeredSplit else { return nil }
        focusSplit = nil
        timer.takeOutStart(of: min(split.part.duration, elapsed))
        awayTime = min(awayTime, elapsed)
        return split
    }

    func noteIdleTime(_ idle: TimeInterval) {
        guard timer.phase == .focus, timer.isRunning else {
            idleTime = 0
            if awayTime != 0, timer.phase != .focus || timer.status == .idle { awayTime = 0 }
            return
        }
        if idle >= Self.shortestAwayTime {
            idleTime = idle
        } else if idleTime > 0 {
            awayTime = min(awayTime + idleTime, elapsed)
            idleTime = 0
        }
    }

    private var elapsed: TimeInterval { timer.phaseDuration - timer.remaining(at: now) }

    var isFocusEndingSoon: Bool {
        timer.phase == .focus && timer.status != .idle && timer.remaining(at: now) <= Self.warningTime
    }

    public func refresh() {
        let before = timer.remaining(at: now)
        synchronize()
        if let completion = timer.tick(at: now) {
            record(completion)
        } else if timer.isRunning, timer.phase == .focus {
            let left = timer.remaining(at: now)
            if before > Self.warningTime, left <= Self.warningTime { onFocusEndingSoon?() }
        }
        startPostponedBreak()
    }

    public var canPostponeBreak: Bool {
        guard timer.phase.isBreak, postponedUntil == nil, let lastCompletion, lastCompletion.phase == .focus else { return false }
        return now.timeIntervalSince(lastCompletion.endedAt) <= Self.longestPostponeOffer
    }

    public func postponeBreak() {
        refresh()
        guard canPostponeBreak else { return }
        timer.resetPhase()
        postponedUntil = now + TimeInterval(Self.postponedMinutes * 60)
    }

    private func startPostponedBreak() {
        guard let start = postponedUntil, now >= start else { return }
        if now.timeIntervalSince(start) <= Self.longestStartDelay {
            onPostponedBreak?()
            toggle()
        }
        postponedUntil = nil
    }

    public func toggle() {
        synchronize()
        if timer.isRunning {
            record(timer.pause(at: now))
            pausedAt = now
        } else {
            let isNewPhase = timer.status == .idle
            if isNewPhase, timer.phase == .focus { stoppedFocus = nil }
            timer.start(at: now)
            if isNewPhase { onPhaseStart?(timer.phase) }
        }
    }

    public func pauseFocus() {
        refresh()
        if timer.phase == .focus, timer.isRunning { toggle() }
    }

    public func startFocus() {
        refresh()
        if timer.phase.isBreak { skip() }
        if !timer.isRunning { toggle() }
    }

    public func startFocus(until end: Date) {
        synchronize()
        guard timer.startFocus(until: end, at: now) else { return }
        stoppedFocus = nil
        onPhaseStart?(.focus)
    }

    public func skip() {
        synchronize()
        let unfinished = unfinishedFocus
        let before = timer
        if let completion = timer.skip(at: now) {
            record(completion)
        } else {
            report(unfinished, of: before)
        }
    }

    @discardableResult
    public func resumeStoppedFocus() -> Bool {
        refresh()
        guard var focus = stoppedFocus else { return false }
        stoppedFocus = nil
        focus.updateConfiguration(timer.configuration)
        focus.focusLength = timer.focusLength
        focus.start(at: now)
        timer = focus
        return true
    }

    public func canChangeLength(byMinutes minutes: Int) -> Bool {
        timer.canChangeLength(by: TimeInterval(minutes * 60), at: now)
    }

    public func changeLength(byMinutes minutes: Int) {
        synchronize()
        if let completion = timer.tick(at: now) {
            record(completion)
        } else {
            timer.changeLength(by: TimeInterval(minutes * 60), at: now)
        }
    }

    public var canSwitchBreak: Bool {
        timer.switchedBreak(at: now) != nil
    }

    public func switchBreak() {
        synchronize()
        if let completion = timer.tick(at: now) {
            record(completion)
        } else if let switched = timer.switchedBreak(at: now) {
            timer = switched
        }
    }

    func moveLastEnd(to end: Date) {
        guard let last = lastCompletion else { return }
        lastCompletion = PomodoroTimer.Completion(
            phase: last.phase,
            duration: last.duration + end.timeIntervalSince(last.endedAt),
            endedAt: end
        )
    }

    public func updateConfiguration(_ configuration: TimerConfiguration) {
        timer.updateConfiguration(configuration)
    }

    func setFocusLength(_ length: TimeInterval?) {
        if timer.focusLength != length { timer.focusLength = length }
    }

    public func resetPhase() {
        synchronize()
        let unfinished = unfinishedFocus
        let before = timer
        postponedUntil = nil
        timer.resetPhase()
        report(unfinished, of: before)
    }

    public func resetCycle() {
        synchronize()
        let unfinished = unfinishedFocus
        let before = timer
        timer.resetCycle()
        report(unfinished, of: before)
    }

    private var unfinishedFocus: PomodoroTimer.Completion? {
        guard timer.phase == .focus, timer.status != .idle else { return nil }
        let end = timer.endsAt.map { min($0, now) } ?? pausedAt ?? now
        let duration = timer.phaseDuration - timer.remaining(at: now)
        return PomodoroTimer.Completion(phase: .focus, duration: duration, endedAt: end)
    }

    private func report(_ unfinished: PomodoroTimer.Completion?, of before: PomodoroTimer) {
        guard let unfinished else { return }
        var focus = before
        let hasEnded = focus.pause(at: now) != nil
        stoppedFocus = hasEnded ? nil : focus
        onUnfinishedFocus?(unfinished)
    }

    private func synchronize() {
        let date = timeSource.date()
        let uptime = timeSource.uptime()
        let clockChange = date.timeIntervalSince(now) - (uptime - lastUptime)
        if abs(clockChange) >= 1 { timer.shiftEnd(by: clockChange) }
        now = date
        lastUptime = uptime
    }

    private func record(_ completion: PomodoroTimer.Completion?) {
        guard let completion else { return }
        lastCompletion = completion
        stoppedFocus = nil
        onCompletion?(completion)
        if timer.isRunning { onPhaseStart?(timer.phase) }
    }
}
