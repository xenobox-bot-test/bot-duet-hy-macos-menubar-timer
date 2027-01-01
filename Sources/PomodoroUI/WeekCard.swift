import Charts
import PomodoroCore
import SwiftUI

struct WeekBars: View {
    @Environment(\.strings) private var strings
    let days: [DailyStatistics]
    let focusesPerDay: Int

    var body: some View {
        Chart(days, id: \.day) { item in
            BarMark(
                x: .value(strings("Day"), item.day, unit: .day),
                y: .value(strings("Minutes"), item.focusTime / 60)
            )
            .foregroundStyle(item.reachesGoal(of: focusesPerDay) ? Color.green : Color.red)
            .accessibilityHidden(true)
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
            }
        }
    }
}

struct WeekCard: View {
    static let scale: CGFloat = 2
    static let width: CGFloat = 360

    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let days: [DailyStatistics]
    let focusesPerDay: Int
    let notes: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Label(PageTurner.dates(of: days, locale: locale), systemImage: "timer")
                    .foregroundStyle(.secondary)
                Text(DailyStatistics.summary(of: days, in: strings))
                    .font(.title.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            WeekBars(days: days, focusesPerDay: focusesPerDay)
                .frame(height: 130)
            ForEach(notes, id: \.self) { Text($0).foregroundStyle(.secondary) }
        }
        .padding(24)
        .frame(width: Self.width, alignment: .leading)
        .background(Color.white)
    }

    @MainActor
    func image(strings: Strings, locale: Locale, timeZone: TimeZone) -> CGImage? {
        let renderer = ImageRenderer(content: self
            .environment(\.strings, strings)
            .environment(\.locale, locale)
            .environment(\.timeZone, timeZone)
            .environment(\.colorScheme, .light))
        renderer.scale = Self.scale
        return renderer.cgImage
    }
}
