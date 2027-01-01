import Foundation

public struct PomodoroTimer: Codable, Equatable, Sendable {
    public enum Status: Codable, Equatable, Sendable {
        case idle
        case running(endsAt: Date)
        case paused(remaining: TimeInterval)
    }

    public var isPaused: Bool {
        if case .paused = status { return true }
        return false
    }

    public struct Completion: Equatable, Sendable {
        public let phase: SessionPhase
        public let duration: TimeInterval
        public let endedAt: Date

        public init(phase: SessionPhase, duration: TimeInterval, endedAt: Date) {
            self.phase = phase
            self.duration = duration
            self.endedAt = endedAt
        }
    }

    static let longestGapBeforeAutomaticStart: TimeInterval = 60
    static let longestPhase = TimeInterval(SessionEntry.minutesRange.upperBound * 60)

    public private(set) var configuration: TimerConfiguration
    public private(set) var phase: SessionPhase = .focus
    public private(set) var status: Status = .idle
    public private(set) var completedFocusesInCycle = 0
    var focusLength: TimeInterval?
    private var startedDuration: TimeInterval?

    public init(configuration: TimerConfiguration = .standard) {
        self.configuration = configuration
    }

    public var isRunning: Bool {
        if case .running = status { return true }
        return false
    }

    public var endsAt: Date? {
        if case .running(let endsAt) = status { return endsAt }
        return nil
    }

    public var phaseDuration: TimeInterval {
        startedDuration ?? duration(of: phase)
    }

    public func duration(of phase: SessionPhase) -> TimeInterval {
        (phase == .focus ? focusLength : nil) ?? configuration.duration(of: phase)
    }

    public var phaseAfterCompletion: SessionPhase {
        guard phase == .focus else { return .focus }
        return completedFocusesInCycle + 1 >= configuration.focusesPerLongBreak ? .longBreak : .shortBreak
    }

    public func remaining(at now: Date) -> TimeInterval {
        switch status {
        case .idle:
            return phaseDuration
        case .running(let endsAt):
            return min(phaseDuration, max(0, endsAt.timeIntervalSince(now)))
        case .paused(let remaining):
            return remaining
        }
    }

    public mutating func start(at now: Date) {
        guard !isRunning else { return }
        startedDuration = phaseDuration
        status = .running(endsAt: now.addingTimeInterval(remaining(at: now)))
    }

    @discardableResult
    public mutating func startFocus(until end: Date, at now: Date) -> Bool {
        let duration = end.timeIntervalSince(now)
        guard phase == .focus, status == .idle, (60...Self.longestPhase).contains(duration) else { return false }
        startedDuration = duration
        status = .running(endsAt: end)
        return true
    }

    @discardableResult
    public mutating func pause(at now: Date) -> Completion? {
        if let completion = finishPhase(at: now) { return completion }
        guard isRunning else { return nil }
        status = .paused(remaining: remaining(at: now))
        return nil
    }

    @discardableResult
    public mutating func tick(at now: Date) -> Completion? {
        guard let completion = finishPhase(at: now) else { return nil }
        let gap = now.timeIntervalSince(completion.endedAt)
        if configuration.startsAutomatically(phase), gap <= Self.longestGapBeforeAutomaticStart {
            start(at: completion.endedAt)
        }
        return completion
    }

    private mutating func finishPhase(at now: Date) -> Completion? {
        guard case .running(let endsAt) = status, now >= endsAt else { return nil }
        let completion = Completion(
            phase: phase,
            duration: phaseDuration,
            endedAt: endsAt
        )
        if phase == .focus { completedFocusesInCycle += 1 }
        advance()
        return completion
    }

    @discardableResult
    public mutating func skip(at now: Date) -> Completion? {
        if let completion = finishPhase(at: now) { return completion }
        advance()
        return nil
    }

    public func canChangeLength(by change: TimeInterval, at now: Date) -> Bool {
        let left = remaining(at: now)
        return status != .idle && left > 0 && left + change > 0 && phaseDuration + change <= Self.longestPhase
    }

    public mutating func changeLength(by change: TimeInterval, at now: Date) {
        guard canChangeLength(by: change, at: now) else { return }
        startedDuration = phaseDuration + change
        switch status {
        case .idle:
            break
        case .running(let endsAt):
            status = .running(endsAt: endsAt.addingTimeInterval(change))
        case .paused(let remaining):
            status = .paused(remaining: remaining + change)
        }
    }

    mutating func takeOutStart(of duration: TimeInterval) {
        guard status != .idle, duration > 0, duration < phaseDuration else { return }
        startedDuration = phaseDuration - duration
    }

    public func switchedBreak(at now: Date) -> PomodoroTimer? {
        guard phase.isBreak else { return nil }
        var timer = self
        timer.phase = phase == .shortBreak ? .longBreak : .shortBreak
        let duration = configuration.duration(of: timer.phase)
        let left = duration - (phaseDuration - remaining(at: now))
        switch status {
        case .idle:
            timer.startedDuration = nil
            return timer
        case .running:
            timer.status = .running(endsAt: now.addingTimeInterval(left))
        case .paused:
            timer.status = .paused(remaining: left)
        }
        timer.startedDuration = duration
        return left > 0 && remaining(at: now) > 0 ? timer : nil
    }

    public mutating func shiftEnd(by offset: TimeInterval) {
        guard case .running(let endsAt) = status else { return }
        status = .running(endsAt: endsAt.addingTimeInterval(offset))
    }

    public mutating func resetPhase() {
        stop()
    }

    public func restored(with configuration: TimerConfiguration, at now: Date) -> PomodoroTimer {
        var timer = self
        timer.configuration = configuration
        timer.completedFocusesInCycle = max(0, completedFocusesInCycle)
        let duration = max(1, phaseDuration)
        switch status {
        case .idle:
            timer.startedDuration = nil
        case .running(let endsAt):
            timer.startedDuration = duration
            timer.status = .running(endsAt: min(endsAt, now.addingTimeInterval(duration)))
        case .paused(let remaining):
            timer.startedDuration = duration
            timer.status = .paused(remaining: min(max(0, remaining), duration))
        }
        return timer
    }

    public mutating func updateConfiguration(_ configuration: TimerConfiguration) {
        self.configuration = configuration
    }

    public mutating func resetCycle() {
        phase = .focus
        stop()
        completedFocusesInCycle = 0
    }

    private mutating func stop() {
        status = .idle
        startedDuration = nil
    }

    private mutating func advance() {
        switch phase {
        case .focus:
            phase = completedFocusesInCycle >= configuration.focusesPerLongBreak ? .longBreak : .shortBreak
        case .shortBreak:
            phase = .focus
        case .longBreak:
            phase = .focus
            completedFocusesInCycle = 0
        }
        stop()
    }
}
