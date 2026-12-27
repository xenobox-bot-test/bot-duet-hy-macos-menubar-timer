import Foundation

public enum RemainingTimeFormatter {
    public static func string(from remaining: TimeInterval) -> String {
        let seconds = wholeSeconds(remaining)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    public static func minutes(from remaining: TimeInterval) -> Int {
        (wholeSeconds(remaining) + 59) / 60
    }

    public static func spokenString(from remaining: TimeInterval, locale: Locale) -> String {
        Duration.seconds(wholeSeconds(remaining))
            .formatted(.units(allowed: [.minutes, .seconds], width: .wide).locale(locale))
    }

    private static func wholeSeconds(_ remaining: TimeInterval) -> Int {
        Int(max(0, remaining).rounded(.up))
    }
}
