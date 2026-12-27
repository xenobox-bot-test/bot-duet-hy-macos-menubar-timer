import Charts
import PomodoroCore
import SwiftUI

struct WeekChart: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let sessions: [SessionRecord]
    let now: Date
    var focusesPerDay = 0
    var onOpen: (Date) -> Void = { _ in }
    @State private var chosenPage = 0

    private var lastPage: Int { StatisticsPages.count(for: sessions, endingAt: now) - 1 }

    var body: some View {
        let lastPage = lastPage
        let page = min(chosenPage, lastPage)
        let days = StatisticsPages.statistics(onPage: page, endingAt: now, sessions: sessions)
        VStack(spacing: 8) {
            HStack {
                turnButton(strings("Previous 7 days"), "chevron.left", to: page + 1, of: lastPage, key: "[")
                VStack(spacing: 0) {
                    Text(page == 0 ? strings("Last 7 days") : dates(of: days))
                    Text(DailyStatistics.summary(of: days, in: strings))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                turnButton(strings("Next 7 days"), "chevron.right", to: page - 1, of: lastPage, key: "]")
            }
            if page < lastPage, let comparison = comparison(of: days, onPage: page) {
                Text(comparison)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let goalDays = goalDays(in: days) {
                Text(goalDays)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            chart(days)
        }
    }

    private func reachesGoal(_ day: DailyStatistics) -> Bool {
        GoalProgress(completed: day.focusCount, target: focusesPerDay)?.isReached ?? false
    }

    private func goalDays(in days: [DailyStatistics]) -> String? {
        let count = days.filter(reachesGoal).count
        let total = days.count
        return count > 0 ? strings("Goal reached on \(count) of \(total) days") : nil
    }

    private func comparison(of days: [DailyStatistics], onPage page: Int) -> String? {
        let earlier = StatisticsPages.statistics(onPage: page + 1, endingAt: now, sessions: sessions)
        return DailyStatistics.comparison(of: days, with: earlier, in: strings)
    }

    private func turnButton(
        _ title: String,
        _ symbol: String,
        to page: Int,
        of lastPage: Int,
        key: KeyEquivalent
    ) -> some View {
        Button { chosenPage = page } label: { Image(systemName: symbol) }
            .buttonStyle(.borderless)
            .keyboardShortcut(key)
            .disabled(!(0...lastPage).contains(page))
            .help(title)
            .accessibilityLabel(title)
    }

    private func chart(_ days: [DailyStatistics]) -> some View {
        Chart(days, id: \.day) { item in
            BarMark(
                x: .value(strings("Day"), item.day, unit: .day),
                y: .value(strings("Minutes"), item.focusTime / 60)
            )
            .foregroundStyle(reachesGoal(item) ? Color.green : Color.red)
            .accessibilityHidden(true)
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                if let plot = proxy.plotFrame.map({ geometry[$0] }) {
                    HStack(spacing: 0) {
                        ForEach(days, id: \.day, content: dayButton)
                    }
                    .frame(width: plot.width, height: plot.height)
                    .offset(x: plot.minX, y: plot.minY)
                }
            }
        }
        .frame(height: 80)
    }

    private func dayButton(_ item: DailyStatistics) -> some View {
        Button { onOpen(item.day) } label: {
            Color.clear
                .overlay(alignment: .bottom) {
                    if reachesGoal(item) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.bottom, 2)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(item.focusCount == 0)
        .help(strings("Click a day to see its sessions"))
        .accessibilityLabel(item.day.formatted(.dateTime.weekday(.wide).month().day().locale(locale)))
        .accessibilityValue(
            [item.summary(in: strings), reachesGoal(item) ? strings("Goal reached") : nil]
                .compactMap { $0 }
                .joined(separator: ", ")
        )
    }

    private func dates(of days: [DailyStatistics]) -> String {
        guard let first = days.first?.day, let last = days.last?.day, first < last else { return "" }
        return (first..<last).formatted(.interval.month(.abbreviated).day().year().locale(locale))
    }
}
