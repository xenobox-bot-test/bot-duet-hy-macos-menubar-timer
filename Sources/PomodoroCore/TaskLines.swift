import Foundation

public enum TaskLines {
    public static func titles(in text: String) -> [String] {
        text.split(whereSeparator: \.isNewline)
            .map { $0.replacing(#/^\s*([-*•]\s+)?(\[[ xX]?\]\s+)?(\d{1,2}[.)]\s+)?/#, with: "") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}
