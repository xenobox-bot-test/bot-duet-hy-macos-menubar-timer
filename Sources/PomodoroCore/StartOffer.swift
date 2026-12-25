import Foundation

public struct StartOffer: Equatable, Sendable {
    public let phase: SessionPhase
    public let madeAt: Date

    public init(phase: SessionPhase, madeAt: Date) {
        self.phase = phase
        self.madeAt = madeAt
    }

    public init?(userInfo: [AnyHashable: Any]) {
        guard
            let phase = (userInfo["phase"] as? String).flatMap(SessionPhase.init(rawValue:)),
            let madeAt = userInfo["madeAt"] as? TimeInterval
        else { return nil }
        self.init(phase: phase, madeAt: Date(timeIntervalSinceReferenceDate: madeAt))
    }

    public var userInfo: [String: Any] {
        ["phase": phase.rawValue, "madeAt": madeAt.timeIntervalSinceReferenceDate]
    }
}
