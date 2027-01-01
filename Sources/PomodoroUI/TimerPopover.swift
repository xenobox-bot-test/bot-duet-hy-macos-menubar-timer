import AppKit
import PomodoroCore
import SwiftUI

public struct TimerPopover: View {
    public enum Place {
        case popover(openWindow: (() -> Void)?)
        case window
    }

    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    private static let topID = "top"
    private static let logID = "log"

    let controller: TimerController
    let tracker: Tracker
    let goal: DailyGoal
    let preferences: AppPreferences?
    let openSettings: () -> Void
    let maxHeight: CGFloat?
    let place: Place
    var heldKeys: () -> NSEvent.ModifierFlags = { NSEvent.modifierFlags }
    @State private var log = SessionLogSelection()

    public init(
        controller: TimerController,
        tracker: Tracker,
        goal: DailyGoal,
        preferences: AppPreferences? = nil,
        maxHeight: CGFloat? = nil,
        place: Place = .popover(openWindow: nil),
        openSettings: @escaping () -> Void
    ) {
        self.controller = controller
        self.tracker = tracker
        self.goal = goal
        self.preferences = preferences
        self.openSettings = openSettings
        self.maxHeight = maxHeight
        self.place = place
    }

    private var heightLimit: CGFloat {
        maxHeight ?? NSScreen.main.map { $0.visibleFrame.height - (isPopover ? 16 : 44) } ?? 800
    }

    private var phase: SessionPhase { controller.timer.phase }

    private var isPopover: Bool {
        if case .popover = place { return true }
        return false
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { scroll in
                ScrollView {
                    content.id(Self.topID)
                }
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: log.day) { _, day in
                    if day != nil { Task { scroll.scrollTo(Self.logID, anchor: .bottom) } }
                }
                .onChange(of: log.timesOpened) {
                    Task { scroll.scrollTo(Self.logID, anchor: .bottom) }
                }
                .onWindowHidden { scroll.scrollTo(Self.topID, anchor: .top) }
            }
            Divider()
            SessionActions(controller: controller, tracker: tracker, closesPopover: isPopover, openSettings: openSettings)
                .padding(.horizontal)
                .padding(.vertical, 12)
        }
        .frame(width: 300)
        .frame(maxHeight: heightLimit)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(OptionClick(controller: controller, isOn: isPopover, heldKeys: heldKeys))
    }

    private var content: some View {
        VStack(spacing: 16) {
            PhaseHeader(
                timer: controller.timer,
                minutesWaiting: controller.minutesWaiting,
                pausedSince: controller.pausedSince,
                breakStart: controller.postponedUntil,
                now: controller.now
            )
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .leading) {
                if case .popover(let openWindow?) = place { OpenWindowButton(openWindow: openWindow) }
            }
            .overlay(alignment: .trailing) {
                if phase == .focus, let preferences { FocusSoundButton(preferences: preferences) }
            }

            Text(controller.remainingText)
                .font(.system(size: 48, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .accessibilityLabel(strings("Time left"))
                .accessibilityValue(controller.spokenRemaining(locale: locale))
                .accessibilityAddTraits(.updatesFrequently)

            ProgressView(value: controller.progress)
                .tint(phase.tint)
                .accessibilityHidden(true)

            VStack(spacing: 4) {
                CycleRow(controller: controller)
                HStack {
                    NextPhaseText(timer: controller.timer)
                    if phase == .focus, controller.timer.status == .idle {
                        FocusEndMenu(now: controller.now) { controller.startFocus(until: $0) }
                    } else if phase == .focus {
                        InterruptionCounter(tracker: tracker)
                    }
                }
                if phase.isBreak { SwitchBreakButton(controller: controller) }
                if controller.canPostponeBreak {
                    Button(
                        strings("\(TimerController.postponedMinutes) more minutes of focus"),
                        action: controller.postponeBreak
                    )
                    .buttonStyle(.link)
                    .font(.caption)
                    .help(strings("The break starts by itself after that, and the time is added to your focus"))
                }
            }

            TimerControls(controller: controller)

            if let minutes = controller.minutesAway {
                AwayTimeNotice(minutes: minutes, takeOut: controller.takeOutAwayTime, keep: controller.keepAwayTime)
            }

            if let split = controller.offeredSplit, let task = tracker.data.tasks.first(where: { $0.id == split.taskID }) {
                FocusSplitNotice(
                    title: task.title,
                    minutes: split.minutes,
                    keep: { tracker.keepSplit(offeredBy: controller) },
                    move: controller.dismissSplit
                )
            }

            if let unfinished = tracker.unfinishedFocus {
                UnfinishedFocusNotice(
                    minutes: unfinished.minutes,
                    resume: controller.stoppedFocus == nil ? nil : {
                        if controller.resumeStoppedFocus() { tracker.forgetUnfinishedFocus() }
                    },
                    log: { tracker.logUnfinishedFocus(at: controller.now) }
                )
            }

            if let overtime = FocusOvertime(controller: controller, tracker: tracker) {
                FocusOvertimeNotice(minutes: overtime.minutes, add: overtime.add)
            }

            if phase.isBreak, let end = controller.lastCompletion?.endedAt, let focus = tracker.focusWithoutNote(endedAt: end) {
                FocusNoteField(tracker: tracker, now: controller.now, focus: focus)
                    .id(focus.session.startedAt)
            }

            if phase.isBreak, let end = controller.lastCompletion?.endedAt,
               let task = tracker.taskAtItsEstimate(afterFocusEndedAt: end) {
                EstimateReachedNotice(task: task, tracker: tracker)
            }

            Divider()
            TaskListView(tracker: tracker, controller: controller, today: DueDay(controller.now, timeZone: timeZone))
            TaskEffortView(tracker: tracker, now: controller.now)
            FocusForecastView(controller: controller, tracker: tracker)
            Divider()
            DailyStatisticsView(
                sessions: tracker.data.sessions,
                goal: goal,
                now: controller.now,
                skipsWeekends: preferences?.keepsStreakOverWeekends ?? false,
                tasksDone: tracker.tasksDone(on: controller.now),
                timer: controller.timer,
                onOpen: { log.open($0) }
            )
            TaskFocusView(data: tracker.data, now: controller.now) { log.open($0) }
            SessionLogView(
                tracker: tracker,
                now: controller.now,
                focusDuration: controller.timer.configuration.focusDuration,
                selection: log
            )
            .id(Self.logID)

            if tracker.storageError != nil || tracker.unreadableFileCopy != nil {
                StorageNotice(tracker: tracker)
            }
        }
        .padding()
        .frame(width: 300)
    }
}

struct PhaseHeader: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    let timer: PomodoroTimer
    var minutesWaiting: Int?
    var pausedSince: Date?
    var breakStart: Date?
    var now: Date?

    var body: some View {
        HStack {
            Label(timer.phase.title(in: strings), systemImage: timer.phase.symbolName)
                .font(.headline)
                .foregroundStyle(timer.phase.tint)
            if let note {
                Text(note)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var note: String? {
        if let end = timer.endsAt.map(text) { return strings("Ends at \(end)") }
        if let start = breakStart.map(text) { return strings("Break at \(start)") }
        if let pause = pausedSince.map(text) { return strings("Paused at \(pause)") }
        if let minutes = minutesWaiting {
            return timer.phase.isBreak
                ? strings("Focus ended \(minutes) min ago")
                : strings("Break ended \(minutes) min ago")
        }
        guard timer.status == .idle, let now else { return nil }
        let end = text(for: now + timer.remaining(at: now))
        return strings("Would end at \(end)")
    }

    private func text(for time: Date) -> String {
        time.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone))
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
            Button(strings("Skip"), systemImage: "forward.end", action: controller.skip)
                .keyboardShortcut("k")
        }
    }
}

struct UnfinishedFocusNotice: View {
    @Environment(\.strings) private var strings
    let minutes: Int
    let resume: (() -> Void)?
    let log: () -> Void

    var body: some View {
        HStack {
            Text(strings("Focused for \(minutes) min"))
                .foregroundStyle(.secondary)
            Spacer()
            if let resume {
                Button(strings("Continue"), action: resume)
                    .help(strings("Goes on from where focus stopped"))
            }
            Button(strings("Add to log"), action: log)
        }
        .buttonStyle(.link)
    }
}

struct AwayTimeNotice: View {
    @Environment(\.strings) private var strings
    let minutes: Int
    let takeOut: () -> Void
    let keep: () -> Void

    var body: some View {
        HStack {
            Text(strings("Away for \(minutes) min"))
                .foregroundStyle(.secondary)
                .help(strings("The mouse and keyboard were not used"))
            Spacer()
            Button(strings("Take it out"), action: takeOut)
                .help(strings("Focus ends that much later"))
            Button(strings("Keep it"), action: keep)
        }
        .buttonStyle(.link)
    }
}

struct FocusSplitNotice: View {
    @Environment(\.strings) private var strings
    let title: String
    let minutes: Int
    let keep: () -> Void
    let move: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(strings("\(title) had \(minutes) min of this focus"))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Button(strings("Leave it there"), action: keep)
                    .help(strings("Saves that time for the earlier task, and the rest counts for the new one"))
                Spacer()
                Button(strings("Move it all"), action: move)
                    .help(strings("Counts the whole focus for the new task"))
            }
            .buttonStyle(.link)
        }
    }
}

struct FocusOvertimeNotice: View {
    @Environment(\.strings) private var strings
    let minutes: Int
    let add: () -> Void

    var body: some View {
        HStack {
            Text(strings("Kept focusing?"))
                .foregroundStyle(.secondary)
            Spacer()
            Button(strings("Add \(minutes) min"), action: add)
                .buttonStyle(.link)
                .monospacedDigit()
                .help(strings("Makes the last focus session longer"))
        }
    }
}

struct EstimateReachedNotice: View {
    @Environment(\.strings) private var strings
    let task: TaskItem
    let tracker: Tracker

    var body: some View {
        HStack {
            Text(strings("Estimate reached"))
                .foregroundStyle(.secondary)
                .help(task.title)
            Spacer()
            if task.completedFocuses < TaskItem.estimateRange.upperBound {
                Button(strings("1 more")) { tracker.setEstimate(task.completedFocuses + 1, for: task.id) }
                    .accessibilityLabel(strings("Plan 1 more session for \(task.title)"))
            }
            Button(strings("Finish task")) { tracker.toggleDone(task.id) }
                .accessibilityLabel(strings("Finish \(task.title)"))
        }
        .buttonStyle(.link)
    }
}

struct FocusNoteField: View {
    @Environment(\.strings) private var strings
    let tracker: Tracker
    let now: Date
    let focus: SavedSession
    let leave: (() -> Void)?
    @State private var note: String

    init(tracker: Tracker, now: Date, focus: SavedSession, note: String = "", leave: (() -> Void)? = nil) {
        self.tracker = tracker
        self.now = now
        self.focus = focus
        self.leave = leave
        _note = State(initialValue: note)
    }

    var body: some View {
        HStack {
            TextField(strings("Note"), text: $note, prompt: Text(strings("What did you just do?")))
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel(strings("Note"))
                .onSubmit(save)
                .onExitCommand(perform: leave)
            if note.contains(where: { !$0.isWhitespace }) {
                Button(strings("Add note"), action: save)
                    .buttonStyle(.link)
            }
        }
    }

    private func save() {
        var entry = SessionEntry(of: focus.session)
        entry.note = note
        tracker.updateSession(focus, to: entry, at: now)
    }
}

private struct OpenWindowButton: View {
    @Environment(\.strings) private var strings
    @Environment(\.dismiss) private var dismiss
    let openWindow: () -> Void

    var body: some View {
        Button {
            dismiss()
            openWindow()
        } label: {
            Image(systemName: "macwindow.on.rectangle")
        }
        .buttonStyle(.borderless)
        .help(strings("Keeps the timer, tasks and statistics open in a window"))
        .accessibilityLabel(strings("Open in a window"))
    }
}

struct SessionActions: View {
    @Environment(\.strings) private var strings
    @Environment(\.dismiss) private var dismiss
    let controller: TimerController
    let tracker: Tracker
    var closesPopover = true
    let openSettings: () -> Void

    var body: some View {
        HStack {
            Button(strings("Restart Cycle"), action: controller.resetCycle)
            Spacer(minLength: 0)
            Button(strings("Export")) {
                if closesPopover { dismiss() }
                SessionExporter.run(tracker.data, strings: strings)
            }
            .disabled(tracker.data.sessions.isEmpty)
            Spacer(minLength: 0)
            Button(strings("Settings")) {
                if closesPopover { dismiss() }
                openSettings()
            }
            .keyboardShortcut(",")
            Spacer(minLength: 0)
            Button(strings("Quit")) { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .buttonStyle(.link)
    }
}

struct NextPhaseText: View {
    @Environment(\.strings) private var strings
    let timer: PomodoroTimer

    var body: some View {
        let next = timer.phaseAfterCompletion
        let name = next.shortTitle(in: strings)
        let minutes = Int((timer.duration(of: next) / 60).rounded())
        Text(strings("Next: \(name), \(minutes) min"))
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(.secondary)
    }
}

struct InterruptionCounter: View {
    @Environment(\.strings) private var strings
    let tracker: Tracker

    var body: some View {
        HStack {
            Button(title, action: tracker.countInterruption)
                .keyboardShortcut("i")
                .help(strings("Counts an interruption in this focus"))
            if tracker.data.interruptions != nil {
                Button(strings("Undo"), action: tracker.takeBackInterruption)
                    .accessibilityLabel(strings("Take back 1 interruption"))
            }
        }
        .buttonStyle(.link)
        .font(.caption)
        .monospacedDigit()
        .fixedSize()
    }

    private var title: String {
        tracker.data.interruptions.map { strings("Interrupted: \($0)") } ?? strings("Interrupted")
    }
}

struct FocusEndMenu: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    let now: Date
    let start: (Date) -> Void

    var body: some View {
        Menu(strings("Focus until…")) {
            ForEach(choices) { choice in
                Button(title(of: choice)) { start(choice.time) }
            }
        }
        .menuStyle(.borderlessButton)
        .font(.caption)
        .controlSize(.small)
        .fixedSize()
        .help(strings("Starts focus that ends at the time you pick"))
    }

    var choices: [FocusEnd] {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = timeZone
        return FocusEnd.choices(after: now, calendar: calendar)
    }

    private func title(of choice: FocusEnd) -> String {
        let time = choice.time.formatted(
            Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone)
        )
        return strings("\(time), \(choice.minutes) min")
    }
}

struct SwitchBreakButton: View {
    @Environment(\.strings) private var strings
    let controller: TimerController

    var body: some View {
        let isShort = controller.timer.phase == .shortBreak
        let configuration = controller.timer.configuration
        let minutes = Int((configuration.duration(of: isShort ? .longBreak : .shortBreak) / 60).rounded())
        Button(
            isShort
                ? strings("Take a long break instead (\(minutes) min)")
                : strings("Take a short break instead (\(minutes) min)"),
            action: controller.switchBreak
        )
        .buttonStyle(.link)
        .font(.caption)
        .disabled(!controller.canSwitchBreak)
    }
}

struct CycleRow: View {
    @Environment(\.strings) private var strings
    let controller: TimerController
    private let step = 5

    var body: some View {
        HStack {
            change(by: -step, title: strings("-\(step) min"), name: strings("Shorten by \(step) minutes"))
                .keyboardShortcut("-")
            Spacer(minLength: 0)
            CycleIndicator(
                completed: controller.timer.completedFocusesInCycle,
                total: controller.timer.configuration.focusesPerLongBreak
            )
            Spacer(minLength: 0)
            change(by: step, title: strings("+\(step) min"), name: strings("Extend by \(step) minutes"))
                .keyboardShortcut("=")
        }
    }

    private func change(by minutes: Int, title: String, name: String) -> some View {
        Button(title) { controller.changeLength(byMinutes: minutes) }
            .buttonStyle(.link)
            .monospacedDigit()
            .disabled(!controller.canChangeLength(byMinutes: minutes))
            .accessibilityLabel(name)
            .help(name)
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
