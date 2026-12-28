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

    var body: some View {
        let weeks = FocusCalendar.statistics(endingAt: now, sessions: sessions)
        let longestStreak = FocusStreak.longest(
            in: sessions,
            focusesPerDay: focusesPerDay,
            skipsWeekends: skipsWeekends
        )
        let longest = weeks.joined().map(\.focusTime).max() ?? 0
        VStack(spacing: 8) {
            VStack(spacing: 0) {
                Text(strings("Last 12 weeks"))
                Text(DailyStatistics.summary(of: Array(weeks.joined()), in: strings))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let first = weeks.first?.first?.day,
                   let hours = FocusHours(sessions: sessions, from: first, to: now) {
                    Text(hours.text(locale: locale, in: strings))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let weekday = FocusWeekday(weeks: weeks) {
                    Text(weekday.text(locale: locale, in: strings))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if longestStreak > 1 {
                    Text(strings("Longest streak: \(longestStreak) days"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            if let best = BestDay(sessions: sessions) {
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
        }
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
