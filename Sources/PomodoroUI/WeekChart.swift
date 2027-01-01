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
    var copyImage: (CGImage) -> Void = { Clipboard.copy($0) }
    @Environment(\.timeZone) private var timeZone
    @State private var chosenPage = 0
    @State private var copiedDays: [DailyStatistics]?

    private var lastPage: Int { StatisticsPages.count(for: sessions, endingAt: now) - 1 }

    var body: some View {
        let lastPage = lastPage
        let page = min(chosenPage, lastPage)
        let days = StatisticsPages.statistics(onPage: page, endingAt: now, sessions: sessions)
        VStack(spacing: 8) {
            HStack {
                PageTurner(
                    title: page == 0 ? strings("Last 7 days") : PageTurner.dates(of: days, locale: locale),
                    days: days,
                    earlier: strings("Previous 7 days"),
                    later: strings("Next 7 days"),
                    page: page,
                    lastPage: lastPage
                ) { chosenPage = $0 }
                copyButton(days, comparison: page < lastPage ? comparison(of: days, onPage: page) : nil)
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

    private func copyButton(_ days: [DailyStatistics], comparison: String?) -> some View {
        let title = copiedDays == days ? strings("Copied") : strings("Copy these 7 days as an image")
        return Button {
            let card = WeekCard(days: days, focusesPerDay: focusesPerDay, notes: [comparison, goalDays(in: days)].compactMap { $0 })
            guard let image = card.image(strings: strings, locale: locale, timeZone: timeZone) else { return }
            copyImage(image)
            copiedDays = days
        } label: {
            Image(systemName: copiedDays == days ? "checkmark" : "photo.on.rectangle")
                .frame(width: 20)
        }
        .buttonStyle(.borderless)
        .disabled(days.allSatisfy { $0.focusCount == 0 })
        .help(title)
        .accessibilityLabel(title)
    }

    private func reachesGoal(_ day: DailyStatistics) -> Bool {
        day.reachesGoal(of: focusesPerDay)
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

    private func chart(_ days: [DailyStatistics]) -> some View {
        WeekBars(days: days, focusesPerDay: focusesPerDay).chartOverlay { proxy in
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
}
