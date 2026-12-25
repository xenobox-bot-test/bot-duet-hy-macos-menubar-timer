import PomodoroCore
import SwiftUI

public struct SettingsView: View {
    @Environment(\.strings) private var strings
    let controller: TimerController
    let configurationStore: ConfigurationStore
    let preferences: AppPreferences
    let loginItem: LoginItem
    let backup: BackupManager

    public init(
        controller: TimerController,
        configurationStore: ConfigurationStore,
        preferences: AppPreferences,
        loginItem: LoginItem,
        backup: BackupManager
    ) {
        self.controller = controller
        self.configurationStore = configurationStore
        self.preferences = preferences
        self.loginItem = loginItem
        self.backup = backup
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(strings("Timer settings"))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            TimerLengthsForm(configuration: controller.timer.configuration) { configuration in
                controller.updateConfiguration(configuration)
                configurationStore.save(configuration)
            }
            Divider()
            PreferencesView(preferences: preferences)
            LoginItemToggle(loginItem: loginItem)
            Divider()
            BackupView(backup: backup)
        }
        .padding(20)
        .frame(width: 308)
        .fixedSize(horizontal: false, vertical: true)
    }
}
