import PomodoroCore
import SwiftUI

private struct StringsKey: EnvironmentKey {
    static let defaultValue = Strings.main
}

extension EnvironmentValues {
    var strings: Strings {
        get { self[StringsKey.self] }
        set { self[StringsKey.self] = newValue }
    }
}
