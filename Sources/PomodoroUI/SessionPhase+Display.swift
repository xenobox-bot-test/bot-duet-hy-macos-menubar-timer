import PomodoroCore
import SwiftUI

extension SessionPhase {
    func title(in strings: Strings) -> String {
        switch self {
        case .focus: return strings("Focus")
        case .shortBreak: return strings("Short Break")
        case .longBreak: return strings("Long Break")
        }
    }

    func shortTitle(in strings: Strings) -> String {
        switch self {
        case .focus: return strings("Focus")
        case .shortBreak: return strings("Short break")
        case .longBreak: return strings("Long break")
        }
    }

    var symbolName: String {
        switch self {
        case .focus: return "timer"
        case .shortBreak: return "cup.and.saucer"
        case .longBreak: return "figure.walk"
        }
    }

    var tint: Color {
        switch self {
        case .focus: return .red
        case .shortBreak: return .green
        case .longBreak: return .blue
        }
    }
}
