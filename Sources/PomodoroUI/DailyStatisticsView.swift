import PomodoroCore
import SwiftUI

struct DailyStatisticsView: View {
    @Environment(\.strings) private var strings
    let sessions: [SessionRecord]
    let goal: DailyGoal
    let now: Date
    var onOpen: (Date) -> Void = { _ in }

    private var today: DailyStatistics {
        DailyStatistics(sessions: sessions, day: now)
    }

    private var streak: String? {
        let days = FocusStreak.days(in: sessions, endingAt: now, focusesPerDay: goal.target)
        guard days > 1 else { return nil }
        return goal.target > 0
            ? strings("Goal reached \(days) days in a row")
            : strings("Focused \(days) days in a row")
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
            if let streak {
                Label {
                    Text(streak).foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                }
                .font(.subheadline)
            }
            DailyGoalView(goal: goal, today: today)
            WeekChart(sessions: sessions, now: now, onOpen: onOpen)
        }
    }
}
