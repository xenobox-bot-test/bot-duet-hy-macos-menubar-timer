import AppKit
import PomodoroCore

enum DroppedTasks {
    static let types: [NSPasteboard.PasteboardType] = [.URL, .string]
    static let linkName = NSPasteboard.PasteboardType("public.url-name")

    static func titles(on pasteboard: NSPasteboard) -> [String] {
        if let url = NSURL(from: pasteboard) as URL?, !url.isFileURL {
            let name = pasteboard.string(forType: linkName).flatMap { TaskLines.titles(in: $0).first }
            guard let name, name != url.absoluteString else { return [url.absoluteString] }
            return ["\(name) \(url.absoluteString)"]
        }
        return TaskLines.titles(in: pasteboard.string(forType: .string) ?? "")
    }
}
