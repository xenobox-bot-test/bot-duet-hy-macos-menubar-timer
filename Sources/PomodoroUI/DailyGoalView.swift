import PomodoroCore
import SwiftUI

struct DailyGoalView: View {
    @Environment(\.strings) private var strings
    let goal: DailyGoal
    let today: DailyStatistics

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
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
