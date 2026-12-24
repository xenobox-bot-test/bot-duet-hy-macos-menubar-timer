import AppKit
import PomodoroCore
import ServiceManagement
import SwiftUI

struct LoginItemToggle: View {
    @Environment(\.strings) private var strings
    let loginItem: LoginItem

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(strings("Open at login"), isOn: Binding(
                get: { loginItem.status != .off },
                set: { loginItem.setEnabled($0) }
            ))
            if loginItem.status == .needsApproval {
                Button(strings("Allow in System Settings")) { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(.link)
            }
            if let errorMessage = loginItem.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            loginItem.refresh()
        }
    }
}
