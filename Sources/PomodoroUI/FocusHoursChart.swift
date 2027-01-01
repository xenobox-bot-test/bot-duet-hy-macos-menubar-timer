import PomodoroCore
import SwiftUI

struct FocusHoursChart: View {
    static let barHeight: CGFloat = 28

    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let hours: FocusHours

    var body: some View {
        let longest = hours.totals.max() ?? 0
        VStack(spacing: 2) {
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<24, id: \.self) { bar(at: $0, longest: longest) }
            }
            HStack(spacing: 0) {
                ForEach([0, 6, 12, 18], id: \.self) { hour in
                    Text(FocusHours.name(of: hour, locale: locale))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .accessibilityHidden(true)
        }
    }

    private func bar(at hour: Int, longest: TimeInterval) -> some View {
        let time = hours.totals[hour]
        let share = longest > 0 ? CGFloat(time / longest) : 0
        let name = FocusHours.name(of: hour, locale: locale)
        let length = DailyStatistics.length(of: time, in: strings)
        return RoundedRectangle(cornerRadius: 1)
            .fill(color(at: hour))
            .frame(height: max(2, Self.barHeight * share))
            .frame(maxWidth: .infinity)
            .frame(height: Self.barHeight, alignment: .bottom)
            .contentShape(Rectangle())
            .help("\(name): \(length)")
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityValue(length)
            .accessibilityHidden(time < 60)
    }

    private func color(at hour: Int) -> Color {
        guard hours.totals[hour] > 0 else { return .primary.opacity(0.08) }
        return .red.opacity(hours.isMostCommon(hour) ? 1 : 0.4)
    }
}
