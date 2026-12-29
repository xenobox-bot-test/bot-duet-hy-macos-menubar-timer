import AppKit

@MainActor
enum MouseClicks {
    static var current: Int { count(in: NSApplication.shared.currentEvent) }

    static func count(in event: NSEvent?) -> Int {
        guard let event, [.leftMouseDown, .leftMouseUp].contains(event.type) else { return 1 }
        return event.clickCount
    }
}
