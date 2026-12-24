import Foundation
import PomodoroCore
import PomodoroUI

@main
@MainActor
struct LoginItemCheck {
    static func main() {
        let loginItem = LoginItem(service: .mainApp())
        report("before", loginItem)
        loginItem.setEnabled(true)
        report("turned on", loginItem)
        let turnedOn = loginItem.status != .off
        loginItem.setEnabled(false)
        report("turned off", loginItem)
        exit(turnedOn && loginItem.status == .off ? 0 : 1)
    }

    private static func report(_ step: String, _ loginItem: LoginItem) {
        print("[login item] \(step): \(loginItem.status), error: \(loginItem.errorMessage ?? "none")")
    }
}
