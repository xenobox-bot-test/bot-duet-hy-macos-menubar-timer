import PomodoroCore
import SwiftUI

struct DailyStatisticsView: View {
    @Environment(\.strings) private var strings
    let sessions: [SessionRecord]
    let goal: DailyGoal
    let now: Date

    private var today: DailyStatistics {
        DailyStatistics(sessions: sessions, day: now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(strings("Today")).font(.headline)
                Spacer()
                Text(today.summary(in: strings))
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            DailyGoalView(goal: goal, today: today)
            WeekChart(sessions: sessions, now: now)
        }
    }
}
