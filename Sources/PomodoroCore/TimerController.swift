import Foundation
import Observation

@MainActor
@Observable
public final class TimerController {
    public private(set) var timer: PomodoroTimer {
        didSet {
            if oldValue != timer { onTimerChange?(timer) }
            if oldValue.isRunning != timer.isRunning { onRunningChange?(timer.isRunning) }
        }
    }
    public private(set) var now: Date
    public private(set) var lastCompletion: PomodoroTimer.Completion?

    @ObservationIgnored public var onTimerChange: ((PomodoroTimer) -> Void)?
    @ObservationIgnored public var onPhaseStart: ((SessionPhase) -> Void)?
    @ObservationIgnored public var onRunningChange: ((Bool) -> Void)?
    @ObservationIgnored public var onCompletion: ((PomodoroTimer.Completion) -> Void)?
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

    public func spokenRemaining(locale: Locale) -> String {
        RemainingTimeFormatter.spokenString(from: timer.remaining(at: now), locale: locale)
    }

    public var progress: Double {
        1 - timer.remaining(at: now) / timer.phaseDuration
    }

    public func refresh() {
        synchronize()
        record(timer.tick(at: now))
    }

    public func toggle() {
        synchronize()
        if timer.isRunning {
            record(timer.pause(at: now))
        } else {
            let isNewPhase = timer.status == .idle
            timer.start(at: now)
            if isNewPhase { onPhaseStart?(timer.phase) }
        }
    }

    public func skip() {
        synchronize()
        record(timer.skip(at: now))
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

    public func updateConfiguration(_ configuration: TimerConfiguration) {
        timer.updateConfiguration(configuration)
    }

    public func resetPhase() {
        synchronize()
        timer.resetPhase()
    }

    public func resetCycle() {
        synchronize()
        timer.resetCycle()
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
        onCompletion?(completion)
        if timer.isRunning { onPhaseStart?(timer.phase) }
    }
}
