import Charts
import PomodoroCore
import SwiftUI

struct DailyStatisticsView: View {
    let sessions: [SessionRecord]
    let goal: DailyGoal
    let now: Date

    private var today: DailyStatistics {
        DailyStatistics(sessions: sessions, day: now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Today").font(.headline)
                Spacer()
                Text(today.summary)
                    .foregroundStyle(.secondary)
            }
            DailyGoalView(goal: goal, today: today)
            Chart(DailyStatistics.recentDays(7, endingAt: now, sessions: sessions), id: \.day) { item in
                BarMark(
                    x: .value("Day", item.day, unit: .day),
                    y: .value("Minutes", item.focusTime / 60)
                )
                .foregroundStyle(.red)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                }
            }
            .frame(height: 80)
        }
    }
}
