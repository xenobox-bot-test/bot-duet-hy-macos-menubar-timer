public enum FocusSoundLevel: String, Codable, CaseIterable, Sendable {
    case quiet
    case medium
    case loud

    public var volume: Float {
        switch self {
        case .quiet: return 0.25
        case .medium: return 0.5
        case .loud: return 1
        }
    }
}
