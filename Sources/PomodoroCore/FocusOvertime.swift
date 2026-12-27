import Foundation

@MainActor
public struct FocusOvertime {
    public let minutes: Int
    private let focus: SavedSession
    private let controller: TimerController
    private let tracker: Tracker

    public init?(controller: TimerController, tracker: Tracker) {
        guard
            controller.timer.phase.isBreak,
            let minutes = controller.minutesWaiting,
            let end = controller.lastCompletion?.endedAt,
            let focus = tracker.lastFocus(endedAt: end),
            SessionEntry.minutesRange.contains(SessionEntry(of: focus.session).minutes + minutes)
        else { return nil }
        self.minutes = minutes
        self.focus = focus
        self.controller = controller
        self.tracker = tracker
    }

    public func add() {
        var entry = SessionEntry(of: focus.session)
        entry.minutes += minutes
        entry.endedAt += TimeInterval(minutes * 60)
        guard tracker.updateSession(focus, to: entry, at: controller.now) else { return }
        controller.moveLastEnd(to: entry.endedAt)
    }
}
