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
    @State var days = 1
    var copy: (String) -> Void = { Clipboard.copy($0) }
    var onOpen: (TaskFocus.ID) -> Void = { _ in }
    @State private var copiedText: String?

    var body: some View {
        let items = TaskFocus.breakdown(of: data, days: days, endingAt: now)
        VStack(spacing: 8) {
            Picker(strings("Period"), selection: $days) {
                Text(strings("Today")).tag(1)
                Text(strings("Last 7 days")).tag(7)
                Text(strings("Last 30 days")).tag(30)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            TaskFocusList(items: items, onOpen: onOpen)
            if !items.isEmpty { copyButton(TaskFocus.text(of: items, dates: dates, in: strings)) }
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

    private var dates: String {
        let first = Calendar.autoupdatingCurrent.date(byAdding: .day, value: 1 - days, to: now) ?? now
        guard first < now else {
            return now.formatted(.dateTime.weekday().month().day().year().locale(locale))
        }
        return (first..<now).formatted(.interval.month(.abbreviated).day().year().locale(locale))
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
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(items) { item in
                        Button { onOpen(item.id) } label: {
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
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(item.name(in: strings))
                        .accessibilityLabel(item.name(in: strings))
                        .accessibilityValue(item.summary(in: strings))
                    }
                }
            }
            .frame(height: min(120, CGFloat(items.count) * 22))
        }
    }
}
