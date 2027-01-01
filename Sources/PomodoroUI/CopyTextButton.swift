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

    static func copy(_ image: CGImage, to pasteboard: NSPasteboard = .general) {
        let bitmap = NSBitmapImageRep(cgImage: image)
        bitmap.size = NSSize(width: CGFloat(image.width) / WeekCard.scale, height: CGFloat(image.height) / WeekCard.scale)
        let item = NSPasteboardItem()
        if let png = bitmap.representation(using: .png, properties: [:]) { item.setData(png, forType: .png) }
        if let tiff = bitmap.tiffRepresentation { item.setData(tiff, forType: .tiff) }
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
    }
}
