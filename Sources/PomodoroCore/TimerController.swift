import Foundation
import Observation

@MainActor
@Observable
public final class TimerController {
    public private(set) var timer: PomodoroTimer
    public private(set) var now: Date
    public private(set) var lastCompletion: PomodoroTimer.Completion?

    @ObservationIgnored public var onCompletion: ((PomodoroTimer.Completion) -> Void)?
    @ObservationIgnored private let currentDate: () -> Date

    public init(
        configuration: TimerConfiguration = .standard,
        currentDate: @escaping () -> Date = { Date() }
    ) {
        self.timer = PomodoroTimer(configuration: configuration)
        self.currentDate = currentDate
        self.now = currentDate()
    }

    public var remainingText: String {
        RemainingTimeFormatter.string(from: timer.remaining(at: now))
    }

    public var progress: Double {
        1 - timer.remaining(at: now) / timer.phaseDuration
    }

    public func refresh() {
        now = currentDate()
        record(timer.tick(at: now))
    }

    public func toggle() {
        now = currentDate()
        if timer.isRunning {
            record(timer.pause(at: now))
        } else {
            timer.start(at: now)
        }
    }

    public func skip() {
        now = currentDate()
        record(timer.skip(at: now))
    }

    public func updateConfiguration(_ configuration: TimerConfiguration) {
        timer.updateConfiguration(configuration)
    }

    public func resetPhase() {
        now = currentDate()
        timer.resetPhase()
    }

    public func resetCycle() {
        now = currentDate()
        timer.resetCycle()
    }

    private func record(_ completion: PomodoroTimer.Completion?) {
        guard let completion else { return }
        lastCompletion = completion
        onCompletion?(completion)
    }
}
