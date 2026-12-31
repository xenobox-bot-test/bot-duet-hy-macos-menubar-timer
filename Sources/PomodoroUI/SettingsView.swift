import AppKit
import PomodoroCore
import SwiftUI

public struct SettingsView: View {
    private static let contentID = "content"

    @Environment(\.strings) private var strings
    let controller: TimerController
    let configurationStore: ConfigurationStore
    let preferences: AppPreferences
    let shortcuts: FocusShortcuts
    let loginItem: LoginItem
    let backup: BackupManager
    let maxHeight: CGFloat?

    public init(
        controller: TimerController,
        configurationStore: ConfigurationStore,
        preferences: AppPreferences,
        shortcuts: FocusShortcuts,
        loginItem: LoginItem,
        backup: BackupManager,
        maxHeight: CGFloat? = nil
    ) {
        self.controller = controller
        self.configurationStore = configurationStore
        self.preferences = preferences
        self.shortcuts = shortcuts
        self.loginItem = loginItem
        self.backup = backup
        self.maxHeight = maxHeight
    }

    private var heightLimit: CGFloat {
        maxHeight ?? NSScreen.main.map { $0.visibleFrame.height - 32 } ?? 800
    }

    public var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                content.id(Self.contentID)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: backup.notice) { _, notice in
                if notice != nil { Task { scroll.scrollTo(Self.contentID, anchor: .bottom) } }
            }
        }
        .frame(width: 308)
        .frame(maxHeight: heightLimit)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var content: some View {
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
            FocusShortcutsView(shortcuts: shortcuts)
            LoginItemToggle(loginItem: loginItem)
            ShortcutList(preferences: preferences)
            Divider()
            BackupView(backup: backup)
        }
        .padding(20)
        .frame(width: 308)
    }
}
