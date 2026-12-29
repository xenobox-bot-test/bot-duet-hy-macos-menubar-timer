import PomodoroCore
import SwiftUI

public struct FloatingTimerView: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let controller: TimerController
    let tracker: Tracker
    let preferences: AppPreferences
    @State private var isDropTarget = false
    @State private var added: String?

    public init(controller: TimerController, tracker: Tracker, preferences: AppPreferences) {
        self.controller = controller
        self.tracker = tracker
        self.preferences = preferences
    }

    private var phase: SessionPhase { controller.timer.phase }
    private var taskTitle: String? { phase == .focus ? tracker.activeTask?.title : nil }

    @MainActor private func actions() -> [MenuAction] {
        SmallTimerMenu.actions(controller: controller, tracker: tracker, preferences: preferences, strings: strings)
    }

    @MainActor private func add(_ tasks: [TaskLines.Line]) {
        tracker.addTasks(tasks)
        added = tasks.count == 1 ? strings("Added \(tasks[0].title)") : strings("Added \(tasks.count) tasks")
    }

    public var body: some View {
        let caption = added ?? taskTitle
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: phase.symbolName)
                    .foregroundStyle(phase.tint)
                VStack(alignment: .leading, spacing: 0) {
                    Text(controller.remainingText)
                        .font(.system(size: caption == nil ? 22 : 18, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    if let caption {
                        Text(caption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .overlay { WindowDragArea(actions: actions, addTasks: add, isTarget: { isDropTarget = $0 }) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(phase.title(in: strings))
            .accessibilityValue([controller.spokenRemaining(locale: locale), taskTitle].compactMap { $0 }.joined(separator: ", "))
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityActions {
                ForEach(actions().filter { $0.isEnabled && $0.choices.isEmpty }) { Button($0.title, action: $0.run) }
            }
            button(
                controller.timer.isRunning ? strings("Pause") : strings("Start"),
                symbol: controller.timer.isRunning ? "pause.fill" : "play.fill",
                action: controller.toggle
            )
            button(strings("Hide the small timer"), symbol: "xmark") {
                preferences.setShowsFloatingTimer(false)
            }
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .frame(width: 176, height: 44)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay(alignment: .bottom) {
            ElapsedLine(progress: controller.progress, tint: phase.tint)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            if isDropTarget {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .task(id: added) {
            guard added != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { added = nil }
        }
    }

    private func button(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }
}

struct ElapsedLine: View {
    let progress: Double
    let tint: Color

    var body: some View {
        GeometryReader { geometry in
            Rectangle()
                .fill(tint)
                .frame(width: geometry.size.width * min(1, max(0, progress)))
        }
        .frame(height: 3)
    }
}
