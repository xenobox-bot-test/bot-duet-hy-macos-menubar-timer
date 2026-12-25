import AppKit
import PomodoroCore
import SwiftUI

public struct TimerPopover: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let controller: TimerController
    let tracker: Tracker
    let settings: ConfigurationStore
    let goal: DailyGoal
    let loginItem: LoginItem
    let preferences: AppPreferences
    let backup: BackupManager
    let maxHeight: CGFloat?

    public init(
        controller: TimerController,
        tracker: Tracker,
        settings: ConfigurationStore,
        goal: DailyGoal,
        loginItem: LoginItem,
        preferences: AppPreferences,
        backup: BackupManager,
        maxHeight: CGFloat? = nil
    ) {
        self.controller = controller
        self.tracker = tracker
        self.settings = settings
        self.goal = goal
        self.loginItem = loginItem
        self.preferences = preferences
        self.backup = backup
        self.maxHeight = maxHeight
    }

    private var heightLimit: CGFloat {
        maxHeight ?? NSScreen.main.map { $0.visibleFrame.height - 16 } ?? 800
    }

    private var phase: SessionPhase { controller.timer.phase }

    public var body: some View {
        ScrollView {
            content
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 300)
        .frame(maxHeight: heightLimit)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var content: some View {
        VStack(spacing: 16) {
            Label(phase.title(in: strings), systemImage: phase.symbolName)
                .font(.headline)
                .foregroundStyle(phase.tint)

            Text(controller.remainingText)
                .font(.system(size: 48, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .accessibilityLabel(strings("Time left"))
                .accessibilityValue(controller.spokenRemaining(locale: locale))
                .accessibilityAddTraits(.updatesFrequently)

            ProgressView(value: controller.progress)
                .tint(phase.tint)
                .accessibilityHidden(true)

            CycleIndicator(
                completed: controller.timer.completedFocusesInCycle,
                total: controller.timer.configuration.focusesPerLongBreak
            )

            TimerControls(controller: controller)

            Divider()
            TaskListView(tracker: tracker)
            Divider()
            DailyStatisticsView(sessions: tracker.data.sessions, goal: goal, now: controller.now)
            TaskFocusView(data: tracker.data, now: controller.now)
            SessionLogView(tracker: tracker)

            TimerLengthsView(configuration: controller.timer.configuration) { configuration in
                controller.updateConfiguration(configuration)
                settings.save(configuration)
            }

            PreferencesView(preferences: preferences)
            LoginItemToggle(loginItem: loginItem)
            BackupView(backup: backup)

            if tracker.storageError != nil || tracker.unreadableFileCopy != nil {
                StorageNotice(tracker: tracker)
            }

            Divider()

            SessionActions(controller: controller, tracker: tracker)
        }
        .padding()
        .frame(width: 300)
    }
}

struct TimerControls: View {
    @Environment(\.strings) private var strings
    let controller: TimerController

    var body: some View {
        HStack {
            Button(strings("Reset"), systemImage: "arrow.counterclockwise", action: controller.resetPhase)
                .keyboardShortcut("r")
            Button(
                controller.timer.isRunning ? strings("Pause") : strings("Start"),
                systemImage: controller.timer.isRunning ? "pause.fill" : "play.fill",
                action: controller.toggle
            )
            .buttonStyle(.borderedProminent)
            .keyboardShortcut("p")
            .help(strings("Control-Option-Command-P works from any app"))
            Button(strings("Skip"), systemImage: "forward.end", action: controller.skip)
                .keyboardShortcut("k")
        }
    }
}

struct SessionActions: View {
    @Environment(\.strings) private var strings
    let controller: TimerController
    let tracker: Tracker

    var body: some View {
        HStack {
            Button(strings("Restart Cycle"), action: controller.resetCycle)
            Spacer()
            Button(strings("Export CSV")) { SessionExporter.run(tracker.data, strings: strings) }
                .disabled(tracker.data.sessions.isEmpty)
            Spacer()
            Button(strings("Quit")) { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .buttonStyle(.link)
    }
}

private struct CycleIndicator: View {
    @Environment(\.strings) private var strings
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
        .accessibilityLabel(strings("\(completed) of \(total) focus sessions done"))
        .accessibilityAddTraits(.isStaticText)
    }
}
