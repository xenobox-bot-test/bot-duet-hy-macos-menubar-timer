import Charts
import PomodoroCore
import SwiftUI

struct WeekChart: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let sessions: [SessionRecord]
    let now: Date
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
            chart(days)
        }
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
            .foregroundStyle(.red)
            .accessibilityLabel(item.day.formatted(.dateTime.weekday(.wide).month().day().locale(locale)))
            .accessibilityValue(item.summary(in: strings))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        if let day = chosenDay(at: location, in: days, proxy, geometry) { onOpen(day) }
                    }
                    .help(strings("Click a day to see its sessions"))
                    .accessibilityHidden(true)
            }
        }
        .frame(height: 80)
    }

    private func chosenDay(
        at location: CGPoint,
        in days: [DailyStatistics],
        _ proxy: ChartProxy,
        _ geometry: GeometryProxy
    ) -> Date? {
        guard
            let plot = proxy.plotFrame.map({ geometry[$0] }),
            (plot.minX...plot.maxX).contains(location.x),
            let date = proxy.value(atX: location.x - plot.minX, as: Date.self)
        else { return nil }
        let calendar = Calendar.autoupdatingCurrent
        return days.first { $0.focusCount > 0 && calendar.isDate($0.day, inSameDayAs: date) }?.day
    }

    private func dates(of days: [DailyStatistics]) -> String {
        guard let first = days.first?.day, let last = days.last?.day, first < last else { return "" }
        return (first..<last).formatted(.interval.month(.abbreviated).day().year().locale(locale))
    }
}
