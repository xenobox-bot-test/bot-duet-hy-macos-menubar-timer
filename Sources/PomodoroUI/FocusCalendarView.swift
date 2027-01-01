import PomodoroCore
import SwiftUI

struct FocusCalendarView: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let sessions: [SessionRecord]
    let now: Date
    var focusesPerDay = 1
    var skipsWeekends = false
    var onOpen: (Date) -> Void = { _ in }

    @State private var chosenPage = 0

    var body: some View {
        let lastPage = FocusCalendar.pageCount(for: sessions, endingAt: now) - 1
        let page = min(chosenPage, lastPage)
        let weeks = FocusCalendar.statistics(onPage: page, endingAt: now, sessions: sessions)
        let days = Array(weeks.joined())
        let longestStreak = FocusStreak.longest(
            in: sessions,
            focusesPerDay: focusesPerDay,
            skipsWeekends: skipsWeekends
        )
        let longest = days.map(\.focusTime).max() ?? 0
        let hours = days.first.flatMap { FocusHours(sessions: sessions, from: $0.day, to: page == 0 ? now : end(of: days)) }
        VStack(spacing: 8) {
            PageTurner(
                title: page == 0 ? strings("Last 12 weeks") : PageTurner.dates(of: days, locale: locale),
                days: days,
                earlier: strings("Previous 12 weeks"),
                later: strings("Next 12 weeks"),
                page: page,
                lastPage: lastPage
            ) { chosenPage = $0 }
            VStack(spacing: 0) {
                if let hours {
                    Text(hours.text(locale: locale, in: strings))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let weekday = FocusWeekday(weeks: weeks, endsToday: page == 0) {
                    Text(weekday.text(locale: locale, in: strings))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if page == 0, longestStreak > 1 {
                    Text(strings("Longest streak: \(longestStreak) days"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            if page == 0, let best = BestDay(sessions: sessions) {
                Button(best.text(now: now, locale: locale, in: strings)) { onOpen(best.day) }
                    .buttonStyle(.link)
                    .font(.caption)
                    .help(strings("Click a day to see its sessions"))
            }
            HStack(alignment: .top, spacing: 3) {
                ForEach(weeks, id: \.first?.day) { week in
                    VStack(spacing: 3) {
                        ForEach(week, id: \.day) { dayButton($0, longest: longest) }
                    }
                }
            }
            if let hours { FocusHoursChart(hours: hours) }
        }
    }

    private func end(of days: [DailyStatistics]) -> Date {
        guard let last = days.last?.day else { return now }
        return Calendar.autoupdatingCurrent.date(byAdding: .day, value: 1, to: last) ?? last
    }

    private func dayButton(_ item: DailyStatistics, longest: TimeInterval) -> some View {
        let name = item.day.formatted(.dateTime.weekday(.wide).month().day().locale(locale))
        return Button { onOpen(item.day) } label: {
            RoundedRectangle(cornerRadius: 2)
                .fill(color(of: item, longest: longest))
                .frame(height: 10)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(item.focusCount == 0)
        .help("\(name): \(item.summary(in: strings))")
        .accessibilityLabel(name)
        .accessibilityValue(item.summary(in: strings))
        .accessibilityHidden(item.focusCount == 0)
    }

    private func color(of item: DailyStatistics, longest: TimeInterval) -> Color {
        guard item.focusCount > 0 else { return .primary.opacity(0.08) }
        return .red.opacity(longest > 0 ? 0.3 + 0.7 * item.focusTime / longest : 0.3)
    }
}
