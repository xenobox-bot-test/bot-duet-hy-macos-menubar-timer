import PomodoroCore
import SwiftUI

struct TaskFocusView: View {
    @Environment(\.strings) private var strings
    let data: TrackerData
    let now: Date
    @State private var days = 1

    var body: some View {
        DisclosureGroup(strings("Focus by task")) {
            VStack(spacing: 8) {
                Picker(strings("Period"), selection: $days) {
                    Text(strings("Today")).tag(1)
                    Text(strings("Last 7 days")).tag(7)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                TaskFocusList(items: TaskFocus.breakdown(of: data, days: days, endingAt: now))
            }
            .padding(.top, 6)
        }
    }
}

struct TaskFocusList: View {
    @Environment(\.strings) private var strings
    let items: [TaskFocus]

    var body: some View {
        if items.isEmpty {
            Text(strings("No focus sessions yet"))
                .foregroundStyle(.secondary)
        } else {
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(items) { item in
                        HStack {
                            Text(item.name(in: strings))
                                .italic(item.title == nil)
                                .lineLimit(1)
                                .help(item.name(in: strings))
                            Spacer()
                            Text(item.summary(in: strings))
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .frame(height: min(120, CGFloat(items.count) * 22))
        }
    }
}
