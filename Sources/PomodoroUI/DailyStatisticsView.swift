import Charts
import PomodoroCore
import SwiftUI

struct DailyStatisticsView: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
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
            Chart(DailyStatistics.recentDays(7, endingAt: now, sessions: sessions), id: \.day) { item in
                BarMark(
                    x: .value(strings("Day"), item.day, unit: .day),
                    y: .value(strings("Minutes"), item.focusTime / 60)
                )
                .foregroundStyle(.red)
                .accessibilityLabel(item.day.formatted(.dateTime.weekday(.wide).month().day().locale(locale)))
                .accessibilityValue(item.summary(in: strings))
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
