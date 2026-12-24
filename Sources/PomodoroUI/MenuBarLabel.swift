import PomodoroCore
import SwiftUI

public struct MenuBarLabel: View {
    let controller: TimerController

    public init(controller: TimerController) {
        self.controller = controller
    }

    public var body: some View {
        HStack {
            Image(systemName: controller.timer.phase.symbolName)
            Text(controller.remainingText).monospacedDigit()
        }
    }
}
