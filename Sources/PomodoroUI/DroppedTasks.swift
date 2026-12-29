import AppKit
import PomodoroCore

enum DroppedTasks {
    static let types: [NSPasteboard.PasteboardType] = [.URL, .string]
    static let linkName = NSPasteboard.PasteboardType("public.url-name")

    static func tasks(on pasteboard: NSPasteboard) -> [TaskLines.Line] {
        if let url = NSURL(from: pasteboard) as URL?, !url.isFileURL {
            let name = pasteboard.string(forType: linkName).flatMap { TaskLines.tasks(in: $0).first?.title }
            guard let name, name != url.absoluteString else { return [TaskLines.Line(title: url.absoluteString)] }
            return [TaskLines.Line(title: "\(name) \(url.absoluteString)")]
        }
        return TaskLines.tasks(in: pasteboard.string(forType: .string) ?? "")
    }
}
