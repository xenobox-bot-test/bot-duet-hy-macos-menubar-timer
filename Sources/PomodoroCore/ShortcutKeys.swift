public enum GlobalShortcut: String, CaseIterable, Sendable {
    case timer = "timerShortcut"
    case task = "taskShortcut"

    public var usualKeys: ShortcutKeys {
        switch self {
        case .timer: return .timer
        case .task: return .task
        }
    }
}

public struct ShortcutKeys: Codable, Equatable, Sendable {
    public struct Modifiers: OptionSet, Codable, Sendable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        public static let command = Modifiers(rawValue: 1 << 8)
        public static let shift = Modifiers(rawValue: 1 << 9)
        public static let option = Modifiers(rawValue: 1 << 11)
        public static let control = Modifiers(rawValue: 1 << 12)

        static let symbols: [(Modifiers, String)] = [
            (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")
        ]
    }

    public static let timer = ShortcutKeys(unchecked: 35, key: "P")
    public static let task = ShortcutKeys(unchecked: 45, key: "N")

    private static let usedInTheApp: Set<String> = ["⌥⌘↑", "⌥⌘↓", "⌥⌘N", "⌥⌘S", "⌥⌘C"]
    private static let namedKeys: [Int: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12"
    ]

    public let keyCode: Int
    public let modifiers: Modifiers
    public let key: String

    public init?(keyCode: Int, modifiers: Modifiers, characters: String) {
        let typed = characters.first.flatMap { character in
            character.isLetter || character.isNumber || character.isPunctuation || character.isSymbol
                ? character.uppercased() : nil
        }
        guard let key = Self.namedKeys[keyCode] ?? typed else { return nil }
        self.init(checked: keyCode, modifiers: modifiers, key: key)
    }

    private init?(checked keyCode: Int, modifiers: Modifiers, key: String) {
        guard
            (0...127).contains(keyCode),
            (1...5).contains(key.count),
            Modifiers.symbols.filter({ modifiers.contains($0.0) }).count >= 2,
            !modifiers.isDisjoint(with: [.control, .command])
        else { return nil }
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }

    private init(unchecked keyCode: Int, key: String) {
        self.keyCode = keyCode
        self.modifiers = [.control, .option, .command]
        self.key = key
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        guard let keys = ShortcutKeys(
            checked: try values.decode(Int.self, forKey: .keyCode),
            modifiers: try values.decode(Modifiers.self, forKey: .modifiers),
            key: try values.decode(String.self, forKey: .key)
        ) else {
            throw DecodingError.dataCorruptedError(forKey: .keyCode, in: values, debugDescription: "unusable shortcut")
        }
        self = keys
    }

    public var text: String {
        Modifiers.symbols.filter { modifiers.contains($0.0) }.map(\.1).joined() + key
    }

    public var isUsedInTheApp: Bool {
        Self.usedInTheApp.contains(text)
    }

    public func hasSameKeys(as other: ShortcutKeys) -> Bool {
        keyCode == other.keyCode && modifiers == other.modifiers
    }
}
