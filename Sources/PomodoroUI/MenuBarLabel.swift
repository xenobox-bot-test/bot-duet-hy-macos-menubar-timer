import PomodoroCore
import SwiftUI

public struct MenuBarLabel: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let controller: TimerController

    public init(controller: TimerController) {
        self.controller = controller
    }

    public var body: some View {
        HStack {
            Image(systemName: controller.timer.phase.symbolName)
            Text(controller.remainingText).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [controller.timer.phase.title(in: strings), controller.spokenRemaining(locale: locale)]
                .joined(separator: ", ")
        )
        .accessibilityAddTraits(.isStaticText)
    }
}
