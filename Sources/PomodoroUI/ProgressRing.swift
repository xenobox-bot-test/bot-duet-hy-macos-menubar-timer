import AppKit
import PomodoroCore

enum ProgressRing {
    enum Center {
        case dot
        case empty
        case pause
    }

    static let side: CGFloat = 16
    private static let lineWidth: CGFloat = 2.5

    static func center(for timer: PomodoroTimer) -> Center {
        guard timer.isRunning else { return .pause }
        return timer.phase.isBreak ? .empty : .dot
    }

    static func image(progress: Double, center: Center) -> NSImage {
        let filled = min(1, max(0, progress))
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { bounds in
            let middle = NSPoint(x: bounds.midX, y: bounds.midY)
            NSColor.black.withAlphaComponent(0.3).setStroke()
            arc(around: middle, from: 0, to: 1).stroke()
            NSColor.black.set()
            if filled > 0 { arc(around: middle, from: 0, to: filled).stroke() }
            switch center {
            case .dot:
                NSBezierPath(ovalIn: NSRect(x: middle.x - 2, y: middle.y - 2, width: 4, height: 4)).fill()
            case .empty:
                break
            case .pause:
                for x in [middle.x - 2.5, middle.x + 1] {
                    NSRect(x: x, y: middle.y - 2.5, width: 1.5, height: 5).fill()
                }
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func arc(around middle: NSPoint, from start: Double, to end: Double) -> NSBezierPath {
        let path = NSBezierPath()
        path.lineWidth = lineWidth
        path.appendArc(
            withCenter: middle,
            radius: (side - lineWidth) / 2,
            startAngle: 90 - 360 * start,
            endAngle: 90 - 360 * end,
            clockwise: true
        )
        return path
    }
}
