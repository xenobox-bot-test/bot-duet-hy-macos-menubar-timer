import Foundation
import Observation

@MainActor
@Observable
final class SessionLogSelection {
    var day: Date?
    var isOpen = false

    func open(_ day: Date) {
        self.day = day
        isOpen = true
    }
}
