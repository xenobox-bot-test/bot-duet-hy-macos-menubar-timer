import XCTest
@testable import PomodoroCore

@MainActor
final class LoginItemTests: XCTestCase {
    private final class FakeSystem {
        var status = LoginItemStatus.off
        var statusAfterRegistering = LoginItemStatus.on
        var error: Error?

        var service: LoginItemService {
            LoginItemService(
                status: { self.status },
                register: {
                    self.status = self.statusAfterRegistering
                    if let error = self.error { throw error }
                },
                unregister: {
                    if let error = self.error { throw error }
                    self.status = .off
                }
            )
        }
    }

    private struct Refused: LocalizedError {
        var errorDescription: String? { "Not permitted" }
    }

    func testTurnsOnAndOff() {
        let system = FakeSystem()
        let loginItem = LoginItem(service: system.service)
        XCTAssertEqual(loginItem.status, .off)
        loginItem.setEnabled(true)
        XCTAssertEqual(loginItem.status, .on)
        loginItem.setEnabled(false)
        XCTAssertEqual(loginItem.status, .off)
        XCTAssertNil(loginItem.errorMessage)
    }

    func testFailureKeepsTheRealStatusAndExplainsIt() {
        let system = FakeSystem()
        system.statusAfterRegistering = .off
        system.error = Refused()
        let loginItem = LoginItem(service: system.service)
        loginItem.setEnabled(true)
        XCTAssertEqual(loginItem.status, .off)
        XCTAssertEqual(loginItem.errorMessage, "Not permitted")
        system.error = nil
        system.statusAfterRegistering = .on
        loginItem.setEnabled(true)
        XCTAssertNil(loginItem.errorMessage)
    }

    func testApprovalRequestReplacesTheError() {
        let system = FakeSystem()
        system.statusAfterRegistering = .needsApproval
        system.error = Refused()
        let loginItem = LoginItem(service: system.service)
        loginItem.setEnabled(true)
        XCTAssertEqual(loginItem.status, .needsApproval)
        XCTAssertNil(loginItem.errorMessage)
    }

    func testChangeMadeInSystemSettingsShowsAfterRefresh() {
        let system = FakeSystem()
        let loginItem = LoginItem(service: system.service)
        system.status = .on
        loginItem.refresh()
        XCTAssertEqual(loginItem.status, .on)
    }
}
