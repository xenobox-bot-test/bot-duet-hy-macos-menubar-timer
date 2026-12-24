import PomodoroCore
import SwiftUI

struct DailyGoalView: View {
    let goal: DailyGoal
    let today: DailyStatistics

    private var progress: GoalProgress? { goal.progress(on: today) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Stepper(
                value: Binding(get: { goal.target }, set: { goal.setTarget($0) }),
                in: DailyGoal.range
            ) {
                HStack(spacing: 4) {
                    Text("Daily goal: \(progress?.summary ?? "off")")
                    if progress?.isReached == true {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .accessibilityLabel("Goal reached")
                    }
                }
            }
            if let progress {
                ProgressView(value: progress.fraction)
                    .tint(progress.isReached ? .green : .red)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
