public enum SessionPhase: String, Codable, CaseIterable, Sendable {
    case focus
    case shortBreak
    case longBreak

    public var isBreak: Bool {
        self != .focus
    }
}
