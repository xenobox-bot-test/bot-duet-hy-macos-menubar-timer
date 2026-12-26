import PomodoroCore
import SwiftUI

public struct FloatingTimerView: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let controller: TimerController
    let preferences: AppPreferences

    public init(controller: TimerController, preferences: AppPreferences) {
        self.controller = controller
        self.preferences = preferences
    }

    private var phase: SessionPhase { controller.timer.phase }

    public var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: phase.symbolName)
                    .foregroundStyle(phase.tint)
                Text(controller.remainingText)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .overlay { WindowDragArea() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(phase.title(in: strings))
            .accessibilityValue(controller.spokenRemaining(locale: locale))
            .accessibilityAddTraits(.updatesFrequently)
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
