import PomodoroCore
import SwiftUI

struct PageTurner: View {
    @Environment(\.strings) private var strings
    let title: String
    let days: [DailyStatistics]
    let earlier: String
    let later: String
    let page: Int
    let lastPage: Int
    let turn: (Int) -> Void

    var body: some View {
        HStack {
            button(earlier, "chevron.left", to: page + 1, key: "[")
            VStack(spacing: 0) {
                Text(title)
                Text(DailyStatistics.summary(of: days, in: strings))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            button(later, "chevron.right", to: page - 1, key: "]")
        }
    }

    static func dates(of days: [DailyStatistics], locale: Locale) -> String {
        guard let first = days.first?.day, let last = days.last?.day, first < last else { return "" }
        return (first..<last).formatted(.interval.month(.abbreviated).day().year().locale(locale))
    }

    private func button(_ title: String, _ symbol: String, to page: Int, key: KeyEquivalent) -> some View {
        Button { turn(page) } label: { Image(systemName: symbol) }
            .buttonStyle(.borderless)
            .keyboardShortcut(key)
            .disabled(!(0...lastPage).contains(page))
            .help(title)
            .accessibilityLabel(title)
    }
}
