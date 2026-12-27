import AppKit
import PomodoroCore
import SwiftUI

struct TaskFocusView: View {
    @Environment(\.strings) private var strings
    let data: TrackerData
    let now: Date
    let onOpen: (TaskFocus.ID) -> Void

    var body: some View {
        DisclosureGroup(strings("Focus by task")) {
            TaskFocusDetails(data: data, now: now, onOpen: onOpen)
                .padding(.top, 6)
        }
    }
}

struct TaskFocusDetails: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let data: TrackerData
    let now: Date
    @State var period = TaskFocusPeriod.today
    var copy: (String) -> Void = { Clipboard.copy($0) }
    var onOpen: (TaskFocus.ID) -> Void = { _ in }
    @State private var isByTag = false
    @State private var copiedText: String?

    var body: some View {
        let end = period.end(in: data, now: now)
        let hasTags = TaskTag.isUsed(in: data.tasks)
        let items = TaskFocus.breakdown(of: data, days: period.days, endingAt: end, byTag: hasTags && isByTag)
        VStack(spacing: 8) {
            HStack {
                Picker(strings("Period"), selection: $period) {
                    ForEach(TaskFocusPeriod.allCases, id: \.self) { period in
                        Text(period.name(in: data, now: now, locale: locale, strings: strings)).tag(period)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()
                Spacer(minLength: 0)
                if hasTags {
                    Toggle(strings("By tag"), isOn: $isByTag)
                        .toggleStyle(.checkbox)
                        .fixedSize()
                }
            }
            TaskFocusList(items: items, onOpen: onOpen)
            if !items.isEmpty { copyButton(TaskFocus.text(of: items, dates: dates(endingAt: end), in: strings)) }
        }
    }

    private func copyButton(_ text: String) -> some View {
        Button(copiedText == text ? strings("Copied") : strings("Copy as text")) {
            copy(text)
            copiedText = text
        }
        .buttonStyle(.link)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func dates(endingAt end: Date) -> String {
        let first = Calendar.autoupdatingCurrent.date(byAdding: .day, value: 1 - period.days, to: end) ?? end
        guard first < end else {
            return end.formatted(.dateTime.weekday().month().day().year().locale(locale))
        }
        return (first..<end).formatted(.interval.month(.abbreviated).day().year().locale(locale))
    }
}

enum Clipboard {
    static func copy(_ text: String, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

struct TaskFocusList: View {
    @Environment(\.strings) private var strings
    let items: [TaskFocus]
    var onOpen: (TaskFocus.ID) -> Void = { _ in }

    var body: some View {
        if items.isEmpty {
            Text(strings("No focus sessions yet"))
                .foregroundStyle(.secondary)
        } else {
            let percentages = TaskFocus.percentages(of: items)
            let showsShares = items.count > 1
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(Array(zip(items, percentages)), id: \.0.id) { item, percentage in
                        row(item, share: showsShares ? percentage : nil)
                    }
                }
            }
            .frame(height: min(120, CGFloat(items.count) * (showsShares ? 38 : 22)))
        }
    }

    private func row(_ item: TaskFocus, share: Int?) -> some View {
        let shareText = share.map { $0 == 0 ? "<1%" : "\($0)%" }
        return Button { onOpen(item.id) } label: {
            VStack(spacing: 2) {
                HStack {
                    Text(item.name(in: strings))
                        .italic(item.title == nil)
                        .lineLimit(1)
                    Spacer()
                    Text(item.summary(in: strings))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let share, let shareText {
                    HStack {
                        ShareBar(fraction: Double(share) / 100)
                        Text(verbatim: shareText)
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(item.name(in: strings))
        .accessibilityLabel(item.name(in: strings))
        .accessibilityValue([item.summary(in: strings), shareText].compactMap { $0 }.joined(separator: ", "))
    }
}

private struct ShareBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geometry in
            Capsule().fill(.primary.opacity(0.08))
            Capsule().fill(.red).frame(width: max(4, geometry.size.width * fraction))
        }
        .frame(height: 4)
    }
}
