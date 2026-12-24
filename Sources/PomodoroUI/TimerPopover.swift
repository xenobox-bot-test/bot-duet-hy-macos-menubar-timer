import AppKit
import PomodoroCore
import SwiftUI

public struct TimerPopover: View {
    let controller: TimerController
    let tracker: Tracker
    let settings: ConfigurationStore
    let goal: DailyGoal
    let loginItem: LoginItem

    public init(
        controller: TimerController,
        tracker: Tracker,
        settings: ConfigurationStore,
        goal: DailyGoal,
        loginItem: LoginItem
    ) {
        self.controller = controller
        self.tracker = tracker
        self.settings = settings
        self.goal = goal
        self.loginItem = loginItem
    }

    private var phase: SessionPhase { controller.timer.phase }

    public var body: some View {
        VStack(spacing: 16) {
            Label(phase.title, systemImage: phase.symbolName)
                .font(.headline)
                .foregroundStyle(phase.tint)

            Text(controller.remainingText)
                .font(.system(size: 48, weight: .semibold, design: .rounded))
                .monospacedDigit()

            ProgressView(value: controller.progress)
                .tint(phase.tint)

            CycleIndicator(
                completed: controller.timer.completedFocusesInCycle,
                total: controller.timer.configuration.focusesPerLongBreak
            )

            HStack {
                Button("Reset", systemImage: "arrow.counterclockwise", action: controller.resetPhase)
                    .keyboardShortcut("r")
                Button(
                    controller.timer.isRunning ? "Pause" : "Start",
                    systemImage: controller.timer.isRunning ? "pause.fill" : "play.fill",
                    action: controller.toggle
                )
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("p")
                .help("Control-Option-Command-P works from any app")
                Button("Skip", systemImage: "forward.end", action: controller.skip)
                    .keyboardShortcut("k")
            }

            Divider()
            TaskListView(tracker: tracker)
            Divider()
            DailyStatisticsView(sessions: tracker.data.sessions, goal: goal, now: controller.now)

            TimerLengthsView(configuration: controller.timer.configuration) { configuration in
                controller.updateConfiguration(configuration)
                settings.save(configuration)
            }

            LoginItemToggle(loginItem: loginItem)

            if let storageError = tracker.storageError {
                Text(storageError)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Divider()

            HStack {
                Button("Restart Cycle", action: controller.resetCycle)
                Spacer()
                Button("Export CSV") { SessionExporter.run(tracker.data) }
                    .disabled(tracker.data.sessions.isEmpty)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .buttonStyle(.link)
        }
        .padding()
        .frame(width: 300)
    }
}

private struct CycleIndicator: View {
    let completed: Int
    let total: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { index in
                Circle()
                    .fill(index < completed ? Color.red : Color.secondary.opacity(0.3))
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(completed) of \(total) focus sessions done")
    }
}
