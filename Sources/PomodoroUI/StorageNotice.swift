import AppKit
import PomodoroCore
import SwiftUI

struct StorageNotice: View {
    @Environment(\.strings) private var strings
    let tracker: Tracker

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let copy = tracker.unreadableFileCopy {
                Text(strings("Your saved records could not be read. The old file was kept, and new records start from zero."))
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button(strings("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([copy]) }
                    Spacer()
                    Button(strings("Dismiss"), action: tracker.dismissUnreadableFileNotice)
                }
                .buttonStyle(.link)
            }
            if let storageError = tracker.storageError {
                Text(strings("Records are not saved yet. The app keeps trying."))
                    .fixedSize(horizontal: false, vertical: true)
                Text(storageError)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
