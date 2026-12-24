import PomodoroCore
import ServiceManagement

public extension LoginItemService {
    static func mainApp() -> LoginItemService {
        LoginItemService(
            status: {
                switch SMAppService.mainApp.status {
                case .enabled: return .on
                case .requiresApproval: return .needsApproval
                default: return .off
                }
            },
            register: { try SMAppService.mainApp.register() },
            unregister: { try SMAppService.mainApp.unregister() }
        )
    }
}
