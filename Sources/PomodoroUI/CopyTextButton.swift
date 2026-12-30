import AppKit
import PomodoroCore
import SwiftUI

struct CopyTextButton: View {
    @Environment(\.strings) private var strings
    let text: String
    let copy: (String) -> Void
    @State private var copiedText: String?

    var body: some View {
        Button(copiedText == text ? strings("Copied") : strings("Copy as text")) {
            copy(text)
            copiedText = text
        }
        .buttonStyle(.link)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

enum Clipboard {
    static func copy(_ text: String, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
