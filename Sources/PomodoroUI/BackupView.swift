import PomodoroCore
import SwiftUI

struct BackupView: View {
    @Environment(\.strings) private var strings
    let backup: BackupManager

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button(strings("Back up")) { BackupPanels.save(backup, strings: strings) }
                Spacer()
                Button(strings("Restore from a backup")) { BackupPanels.restore(backup, strings: strings) }
            }
            if let notice = backup.notice {
                HStack {
                    Text(message(for: notice))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if case .restored = notice {
                        Button(strings("Undo")) { BackupPanels.undo(backup, strings: strings) }
                    }
                    Button(strings("Dismiss"), action: backup.dismissNotice)
                }
            }
        }
        .buttonStyle(.link)
    }

    private func message(for notice: BackupManager.Notice) -> String {
        switch notice {
        case .restored: return strings("Backup restored.")
        case .undone: return strings("Your earlier records are back.")
        }
    }
}
