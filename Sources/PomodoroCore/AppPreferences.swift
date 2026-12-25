import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    static let menuBarContentKey = "menuBarContent"

    public private(set) var menuBarContent: MenuBarContent
    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
        menuBarContent = defaults.string(forKey: Self.menuBarContentKey)
            .flatMap(MenuBarContent.init(rawValue:)) ?? .timeLeft
    }

    public func setMenuBarContent(_ content: MenuBarContent) {
        menuBarContent = content
        defaults.set(content.rawValue, forKey: Self.menuBarContentKey)
    }
}
