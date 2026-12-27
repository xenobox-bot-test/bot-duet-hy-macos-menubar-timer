import PomodoroCore
import SwiftUI

struct DailyGoalView: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    let goal: DailyGoal
    let today: DailyStatistics
    var timer: PomodoroTimer?
    var now = Date()

    private var progress: GoalProgress? { goal.progress(on: today) }
    private var status: String { progress?.summary(in: strings) ?? strings("off") }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Stepper(
                value: Binding(get: { goal.target }, set: { goal.setTarget($0) }),
                in: DailyGoal.range
            ) {
                HStack(spacing: 4) {
                    Text(strings("Daily goal: \(status)"))
                    if progress?.isReached == true {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
            }
            .accessibilityAdjustable(
                strings("Daily goal"),
                value: progress?.isReached == true ? "\(status), \(strings("Goal reached"))" : status,
                current: goal.target,
                in: DailyGoal.range
            ) { goal.setTarget($0) }
            if let progress {
                ProgressView(value: progress.fraction)
                    .tint(progress.isReached ? .green : .red)
                    .accessibilityHidden(true)
                if let reachedAt = reachedAt(progress) {
                    Text(strings("Goal reached around \(reachedAt)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func reachedAt(_ progress: GoalProgress) -> String? {
        timer
            .flatMap { FocusForecast.goalTime(for: progress, after: $0, now: now, timeZone: timeZone) }?
            .formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone))
    }
}
