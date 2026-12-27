import PomodoroCore
import SwiftUI

struct DailyStatisticsView: View {
    @Environment(\.strings) private var strings
    let sessions: [SessionRecord]
    let goal: DailyGoal
    let now: Date
    var skipsWeekends = false
    var tasksDone = 0
    var timer: PomodoroTimer?
    var onOpen: (Date) -> Void = { _ in }
    @State private var showsWeeks = false

    private var today: DailyStatistics {
        DailyStatistics(sessions: sessions, day: now)
    }

    private var streak: String? {
        let days = FocusStreak.days(in: sessions, endingAt: now, focusesPerDay: goal.target, skipsWeekends: skipsWeekends)
        guard days > 1 else { return nil }
        return goal.target > 0
            ? strings("Goal reached \(days) days in a row")
            : strings("Focused \(days) days in a row")
    }

    private var switchButton: some View {
        let title = showsWeeks ? strings("Show 7 days") : strings("Show 12 weeks")
        return Button { showsWeeks.toggle() } label: {
            Image(systemName: showsWeeks ? "chart.bar.fill" : "calendar")
        }
        .buttonStyle(.borderless)
        .help(title)
        .accessibilityLabel(title)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack {
                    Text(strings("Today")).font(.headline)
                    Spacer()
                    Text(today.summary(in: strings))
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                switchButton
            }
            if let streak {
                Label {
                    Text(streak).foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                }
                .font(.subheadline)
            }
            if tasksDone > 0 {
                Label {
                    Text(tasksDone == 1 ? strings("\(tasksDone) task done today") : strings("\(tasksDone) tasks done today"))
                        .foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
                .font(.subheadline)
            }
            DailyGoalView(goal: goal, today: today, timer: timer, now: now)
            if showsWeeks {
                FocusCalendarView(
                    sessions: sessions,
                    now: now,
                    focusesPerDay: goal.target,
                    skipsWeekends: skipsWeekends,
                    onOpen: onOpen
                )
            } else {
                WeekChart(sessions: sessions, now: now, focusesPerDay: goal.target, onOpen: onOpen)
            }
        }
    }
}
