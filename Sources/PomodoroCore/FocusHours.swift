import Foundation

public struct FocusHours: Equatable, Sendable {
    public static let length = 2
    static let fewestSessions = 3
    private static let hour: TimeInterval = 3600

    public let start: Int
    public let totals: [TimeInterval]

    public init?(sessions: [SessionRecord], from first: Date, to now: Date, timeZone: TimeZone = .autoupdatingCurrent) {
        var zones: [String: TimeZone] = [:]
        var totals = Array(repeating: 0.0, count: 24)
        var count = 0
        for session in sessions.reversed() {
            if session.endedAt < first { break }
            guard session.phase == .focus, session.endedAt <= now else { continue }
            var zone = timeZone
            if let identifier = session.timeZoneIdentifier {
                zone = zones[identifier] ?? TimeZone(identifier: identifier) ?? timeZone
                zones[identifier] = zone
            }
            Self.add(session, in: zone, to: &totals)
            count += 1
        }
        guard count >= Self.fewestSessions else { return nil }
        let windows = (0..<24).map { start in
            (0..<Self.length).reduce(0) { $0 + totals[(start + $1) % 24] }
        }
        guard let most = windows.max(), most > 0 else { return nil }
        let best = (0..<24).filter { windows[$0] == most }
        start = best.max { (totals[$0], -$0) < (totals[$1], -$1) } ?? 0
        self.totals = totals
    }

    public func isMostCommon(_ hour: Int) -> Bool {
        (0..<Self.length).contains { (start + $0) % 24 == hour }
    }

    private static func add(_ session: SessionRecord, in zone: TimeZone, to totals: inout [TimeInterval]) {
        let end = session.endedAt.timeIntervalSinceReferenceDate + TimeInterval(zone.secondsFromGMT(for: session.endedAt))
        var time = end - session.duration
        while time < end {
            let index = (time / hour).rounded(.down)
            let next = min(end, (index + 1) * hour)
            totals[Int(index - (index / 24).rounded(.down) * 24)] += next - time
            time = next
        }
    }

    public func text(locale: Locale, in strings: Strings = .main) -> String {
        let from = Self.name(of: start, locale: locale)
        let to = Self.name(of: (start + Self.length) % 24, locale: locale)
        return strings("Most focus between \(from) and \(to)")
    }

    public static func name(of hour: Int, locale: Locale) -> String {
        let style = Date.FormatStyle(locale: locale, timeZone: .gmt).hour()
        return Date(timeIntervalSinceReferenceDate: TimeInterval(hour) * Self.hour).formatted(style)
    }
}
