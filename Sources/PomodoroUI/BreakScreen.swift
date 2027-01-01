import AppKit
import Carbon.HIToolbox
import PomodoroCore
import SwiftUI

@MainActor
public final class BreakScreen {
    private let controller: TimerController
    private let tracker: Tracker?
    private let isOn: () -> Bool
    private let summary: @MainActor (Strings) -> BreakSummary
    private let finishStep: @MainActor () -> Void
    private let screens: () -> [CGRect]
    private let level: NSWindow.Level
    private(set) var panels: [NSPanel] = []
    private var coveredFrames: [CGRect] = []
    private var isHiddenForThisBreak = false

    public convenience init(
        controller: TimerController,
        tracker: Tracker,
        summary: @escaping @MainActor (Strings) -> BreakSummary,
        finishStep: @escaping @MainActor () -> Void,
        isOn: @escaping () -> Bool
    ) {
        self.init(
            controller: controller,
            tracker: tracker,
            isOn: isOn,
            summary: summary,
            finishStep: finishStep,
            screens: { NSScreen.screens.map(\.frame) }
        )
    }

    init(
        controller: TimerController,
        tracker: Tracker? = nil,
        isOn: @escaping () -> Bool,
        summary: @escaping @MainActor (Strings) -> BreakSummary = { _ in .empty },
        finishStep: @escaping @MainActor () -> Void = {},
        screens: @escaping () -> [CGRect],
        level: NSWindow.Level = .screenSaver
    ) {
        self.controller = controller
        self.tracker = tracker
        self.isOn = isOn
        self.summary = summary
        self.finishStep = finishStep
        self.screens = screens
        self.level = level
    }

    public func update() {
        let timer = controller.timer
        if !timer.phase.isBreak || timer.status == .idle { isHiddenForThisBreak = false }
        guard isOn(), timer.phase.isBreak, timer.isRunning, !isHiddenForThisBreak else { return close() }
        let frames = screens()
        if coveredFrames != frames { open(on: frames) }
    }

    func hide() {
        isHiddenForThisBreak = true
        close()
    }

    func skip() {
        close()
        controller.skip()
    }

    func postpone() {
        close()
        controller.postponeBreak()
    }

    private func open(on frames: [CGRect]) {
        close()
        coveredFrames = frames
        panels = frames.map { frame in
            let panel = CoverPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.onEscape = { [weak self] in self?.hide() }
            panel.contentView = ClickThroughHostingView(rootView: BreakScreenView(
                controller: controller,
                tracker: tracker,
                summary: summary,
                finishStep: finishStep,
                hide: { [weak self] in self?.hide() },
                skip: { [weak self] in self?.skip() },
                postpone: { [weak self] in self?.postpone() }
            ))
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.level = level
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            panel.hidesOnDeactivate = false
            panel.isReleasedWhenClosed = false
            panel.setFrame(frame, display: true)
            panel.orderFrontRegardless()
            return panel
        }
        panels.first?.makeKey()
    }

    private func close() {
        let closing = panels
        panels = []
        coveredFrames = []
        closing.forEach { $0.close() }
    }
}

private final class CoverPanel: KeyPanel {
    var onEscape: () -> Void = {}

    override func keyDown(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Escape) { onEscape() } else { super.keyDown(with: event) }
    }
}

struct BreakScreenView: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let controller: TimerController
    var tracker: Tracker?
    var summary: @MainActor (Strings) -> BreakSummary = { _ in .empty }
    var finishStep: @MainActor () -> Void = {}
    let hide: () -> Void
    let skip: () -> Void
    var postpone: () -> Void = {}

    private var phase: SessionPhase { controller.timer.phase }

    var body: some View {
        let next = summary(strings)
        VStack(spacing: 16) {
            Label(phase.title(in: strings), systemImage: phase.symbolName)
                .font(.title)
                .foregroundStyle(phase.tint)
            Text(controller.remainingText)
                .font(.system(size: 96, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .accessibilityLabel(strings("Time left"))
                .accessibilityValue(controller.spokenRemaining(locale: locale))
                .accessibilityAddTraits(.updatesFrequently)
            Text(BreakTip.text(for: phase, after: tracker?.data.sessions ?? [], in: strings))
                .font(.title3)
                .foregroundStyle(.white.opacity(0.8))
            if next != .empty {
                VStack(spacing: 6) {
                    if let task = next.task {
                        Text(strings("Up next: \(task)"))
                            .font(.title2)
                    }
                    if let step = next.step {
                        Button(action: finishStep) {
                            Label(step, systemImage: "square")
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white.opacity(0.8))
                        .help(strings("Mark \(step) as done"))
                        .accessibilityLabel(strings("Mark \(step) as done"))
                    }
                    if let today = next.today {
                        Text(strings("Today: \(today)"))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
                .lineLimit(1)
                .frame(maxWidth: 640)
                .padding(.top, 8)
            }
            if let tracker, let end = controller.lastCompletion?.endedAt, let focus = tracker.focusWithoutNote(endedAt: end) {
                FocusNoteField(tracker: tracker, now: controller.now, focus: focus, leave: hide)
                    .id(focus.session.startedAt)
                    .frame(width: 360)
                    .padding(.top, 8)
            }
            HStack(spacing: 12) {
                Button(strings("Hide this screen"), action: hide)
                    .keyboardShortcut(.cancelAction)
                if controller.canPostponeBreak {
                    Button(strings("\(TimerController.postponedMinutes) more minutes of focus"), action: postpone)
                }
                Button(strings("Skip the break"), action: skip)
            }
            .controlSize(.large)
            .padding(.top, 8)
        }
        .foregroundStyle(.white)
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.88))
        .environment(\.colorScheme, .dark)
    }
}
