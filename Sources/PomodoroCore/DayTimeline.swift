import Foundation

public struct DayTimeline: Equatable, Sendable {
    public struct Block: Equatable, Sendable {
        public let phase: SessionPhase
        public let position: Double
        public let length: Double
    }

    private static let day: TimeInterval = 24 * 3600

    public let blocks: [Block]
    private let start: TimeInterval
    private let end: TimeInterval

    public init?(sessions: [SessionRecord], timeZone: TimeZone = .autoupdatingCurrent) {
        let spans = sessions.compactMap { session -> (phase: SessionPhase, start: TimeInterval, end: TimeInterval)? in
            let zone = session.timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? timeZone
            let end = session.endedAt.timeIntervalSinceReferenceDate + TimeInterval(zone.secondsFromGMT(for: session.endedAt))
            let start = max(end - session.duration, (end / Self.day).rounded(.down) * Self.day)
            return start < end ? (session.phase, start, end) : nil
        }
        guard spans.count > 1, let first = spans.map(\.start).min(), let last = spans.map(\.end).max() else { return nil }
        start = first
        end = last
        blocks = spans.sorted { $0.start < $1.start }.map {
            Block(phase: $0.phase, position: ($0.start - first) / (last - first), length: ($0.end - $0.start) / (last - first))
        }
    }

    public func startText(locale: Locale) -> String { text(of: start, locale: locale) }

    public func endText(locale: Locale) -> String { text(of: end, locale: locale) }

    private func text(of time: TimeInterval, locale: Locale) -> String {
        Date(timeIntervalSinceReferenceDate: time)
            .formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: .gmt))
    }
}
