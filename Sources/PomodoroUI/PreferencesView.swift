import PomodoroCore
import SwiftUI

struct PreferencesView: View {
    @Environment(\.strings) private var strings
    let preferences: AppPreferences

    var body: some View {
        Picker(strings("Menu bar"), selection: Binding(
            get: { preferences.menuBarContent },
            set: { preferences.setMenuBarContent($0) }
        )) {
            ForEach(MenuBarContent.allCases, id: \.self) { content in
                Text(name(of: content)).tag(content)
            }
        }
        .pickerStyle(.menu)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func name(of content: MenuBarContent) -> String {
        switch content {
        case .icon: return strings("Icon only")
        case .timeLeft: return strings("Icon and time left")
        case .task: return strings("Icon, time left, and task")
        }
    }
}
