import Foundation

public struct PomodoroTimer: Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case idle
        case running(endsAt: Date)
        case paused(remaining: TimeInterval)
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

    public let configuration: TimerConfiguration
    public private(set) var phase: SessionPhase = .focus
    public private(set) var status: Status = .idle
    public private(set) var completedFocusesInCycle = 0

    public init(configuration: TimerConfiguration = .standard) {
        self.configuration = configuration
    }

    public var isRunning: Bool {
        if case .running = status { return true }
        return false
    }

    public func remaining(at now: Date) -> TimeInterval {
        let duration = configuration.duration(of: phase)
        switch status {
        case .idle:
            return duration
        case .running(let endsAt):
            return min(duration, max(0, endsAt.timeIntervalSince(now)))
        case .paused(let remaining):
            return remaining
        }
    }

    public mutating func start(at now: Date) {
        guard !isRunning else { return }
        status = .running(endsAt: now.addingTimeInterval(remaining(at: now)))
    }

    @discardableResult
    public mutating func pause(at now: Date) -> Completion? {
        if let completion = tick(at: now) { return completion }
        guard isRunning else { return nil }
        status = .paused(remaining: remaining(at: now))
        return nil
    }

    @discardableResult
    public mutating func tick(at now: Date) -> Completion? {
        guard case .running(let endsAt) = status, now >= endsAt else { return nil }
        let completion = Completion(
            phase: phase,
            duration: configuration.duration(of: phase),
            endedAt: endsAt
        )
        if phase == .focus { completedFocusesInCycle += 1 }
        advance()
        return completion
    }

    @discardableResult
    public mutating func skip(at now: Date) -> Completion? {
        if let completion = tick(at: now) { return completion }
        advance()
        return nil
    }

    public mutating func resetPhase() {
        status = .idle
    }

    public mutating func resetCycle() {
        phase = .focus
        status = .idle
        completedFocusesInCycle = 0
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
        status = .idle
    }
}
