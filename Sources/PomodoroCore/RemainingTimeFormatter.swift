import Foundation

public enum RemainingTimeFormatter {
    public static func string(from remaining: TimeInterval) -> String {
        let seconds = Int(max(0, remaining).rounded(.up))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
