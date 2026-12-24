import Foundation
import PomodoroCore
import PomodoroUI

let loginItem = LoginItem(service: .mainApp())
print("[login item] before: \(loginItem.status)")
loginItem.setEnabled(true)
print("[login item] turned on: \(loginItem.status), error: \(loginItem.errorMessage ?? "none")")
let turnedOn = loginItem.status != .off
loginItem.setEnabled(false)
print("[login item] turned off: \(loginItem.status), error: \(loginItem.errorMessage ?? "none")")
exit(turnedOn && loginItem.status == .off ? 0 : 1)
