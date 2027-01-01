import PomodoroCore
import SwiftUI

enum TagColor {
    static let palette: [Color] = [.blue, .green, .orange, .purple, .teal, .pink, .yellow, .brown]

    static func index(for tag: TaskTag) -> Int {
        let sum = tag.key.precomposedStringWithCanonicalMapping.utf8.reduce(UInt32(2_166_136_261)) {
            ($0 ^ UInt32($1)) &* 16_777_619
        }
        return Int(sum % UInt32(palette.count))
    }

    static func marked(_ title: String) -> AttributedString {
        guard let tag = TaskTag(in: title), let range = tag.range(in: title) else { return AttributedString(title) }
        var name = AttributedString(String(title[range]))
        name.swiftUI.backgroundColor = palette[index(for: tag)].opacity(0.25)
        return AttributedString(String(title[..<range.lowerBound])) + name + AttributedString(String(title[range.upperBound...]))
    }
}
