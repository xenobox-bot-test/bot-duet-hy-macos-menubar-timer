import Foundation
import Observation

public enum LoginItemStatus: Equatable, Sendable {
    case off
    case on
    case needsApproval
}

public struct LoginItemService {
    let status: () -> LoginItemStatus
    let register: () throws -> Void
    let unregister: () throws -> Void

    public init(
        status: @escaping () -> LoginItemStatus,
        register: @escaping () throws -> Void,
        unregister: @escaping () throws -> Void
    ) {
        self.status = status
        self.register = register
        self.unregister = unregister
    }
}

@MainActor
@Observable
public final class LoginItem {
    public private(set) var status: LoginItemStatus
    public private(set) var errorMessage: String?

    @ObservationIgnored private let service: LoginItemService

    public init(service: LoginItemService) {
        self.service = service
        self.status = service.status()
    }

    public func setEnabled(_ isEnabled: Bool) {
        do {
            try isEnabled ? service.register() : service.unregister()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }

    public func refresh() {
        let current = service.status()
        if status != current { status = current }
        if status == .needsApproval { errorMessage = nil }
    }
}
