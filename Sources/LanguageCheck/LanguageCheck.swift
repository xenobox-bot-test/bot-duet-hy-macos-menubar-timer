import Foundation
import PomodoroCore

@main
struct LanguageCheck {
    static func main() {
        let alert = SessionAlert(completed: .focus, next: .shortBreak)
        print(Bundle.main.preferredLocalizations.first ?? "none", alert.title, alert.body, separator: " | ")
    }
}
