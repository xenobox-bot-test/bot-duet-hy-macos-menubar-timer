import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    static let menuBarContentKey = "menuBarContent"
    static let playsAlertSoundKey = "playsAlertSound"
    static let warnsBeforeEndKey = "warnsBeforeEnd"
    static let remindsAfterBreakKey = "remindsAfterBreak"
    static let remindsWhenPausedKey = "remindsWhenPaused"
    static let remindsOfDueTasksKey = "remindsOfDueTasks"
    static let sumsUpTheDayKey = "sumsUpTheDay"
    static let pausesWhenLockedKey = "pausesWhenLocked"
    static let keepsScreenOnKey = "keepsScreenOn"
    static let coversScreenOnBreaksKey = "coversScreenOnBreaks"
    static let playsFocusSoundKey = "playsFocusSound"
    static let focusSoundLevelKey = "focusSoundLevel"
    static let keepsStreakOverWeekendsKey = "keepsStreakOverWeekends"
    static let showsFloatingTimerKey = "showsFloatingTimer"
    static let showsLargeFloatingTimerKey = "showsLargeFloatingTimer"
    static let usesGlobalShortcutKey = "usesGlobalShortcut"

    public private(set) var menuBarContent: MenuBarContent
    public private(set) var playsAlertSound: Bool
    public private(set) var warnsBeforeEnd: Bool
    public private(set) var remindsAfterBreak: Bool
    public private(set) var remindsWhenPaused: Bool
    public private(set) var remindsOfDueTasks: Bool
    public private(set) var sumsUpTheDay: Bool
    public private(set) var pausesWhenLocked: Bool
    public private(set) var keepsScreenOn: Bool
    public private(set) var coversScreenOnBreaks: Bool
    public private(set) var playsFocusSound: Bool
    public private(set) var focusSoundLevel: FocusSoundLevel
    public private(set) var keepsStreakOverWeekends: Bool
    public private(set) var showsFloatingTimer: Bool
    public private(set) var showsLargeFloatingTimer: Bool
    public private(set) var usesGlobalShortcut: Bool
    private var changedKeys: [GlobalShortcut: ShortcutKeys]
    @ObservationIgnored public var onFloatingTimerChange: ((Bool) -> Void)?
    @ObservationIgnored public var onFloatingTimerSizeChange: ((Bool) -> Void)?
    @ObservationIgnored public var onGlobalShortcutChange: ((Bool) -> Void)?
    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
        menuBarContent = defaults.string(forKey: Self.menuBarContentKey)
            .flatMap(MenuBarContent.init(rawValue:)) ?? .timeLeft
        playsAlertSound = defaults.object(forKey: Self.playsAlertSoundKey) as? Bool ?? true
        warnsBeforeEnd = defaults.bool(forKey: Self.warnsBeforeEndKey)
        remindsAfterBreak = defaults.bool(forKey: Self.remindsAfterBreakKey)
        remindsWhenPaused = defaults.bool(forKey: Self.remindsWhenPausedKey)
        remindsOfDueTasks = defaults.bool(forKey: Self.remindsOfDueTasksKey)
        sumsUpTheDay = defaults.bool(forKey: Self.sumsUpTheDayKey)
        pausesWhenLocked = defaults.bool(forKey: Self.pausesWhenLockedKey)
        keepsScreenOn = defaults.bool(forKey: Self.keepsScreenOnKey)
        coversScreenOnBreaks = defaults.bool(forKey: Self.coversScreenOnBreaksKey)
        playsFocusSound = defaults.bool(forKey: Self.playsFocusSoundKey)
        focusSoundLevel = defaults.string(forKey: Self.focusSoundLevelKey).flatMap(FocusSoundLevel.init(rawValue:)) ?? .loud
        keepsStreakOverWeekends = defaults.bool(forKey: Self.keepsStreakOverWeekendsKey)
        showsFloatingTimer = defaults.bool(forKey: Self.showsFloatingTimerKey)
        showsLargeFloatingTimer = defaults.bool(forKey: Self.showsLargeFloatingTimerKey)
        usesGlobalShortcut = defaults.object(forKey: Self.usesGlobalShortcutKey) as? Bool ?? true
        changedKeys = GlobalShortcut.allCases.reduce(into: [:]) { keys, shortcut in
            keys[shortcut] = defaults.data(forKey: shortcut.rawValue)
                .flatMap { try? JSONDecoder().decode(ShortcutKeys.self, from: $0) }
        }
    }

    public func keys(for shortcut: GlobalShortcut) -> ShortcutKeys {
        changedKeys[shortcut] ?? shortcut.usualKeys
    }

    public func setKeys(_ keys: ShortcutKeys, for shortcut: GlobalShortcut) {
        guard keys != self.keys(for: shortcut) else { return }
        changedKeys[shortcut] = keys
        defaults.set(try? JSONEncoder().encode(keys), forKey: shortcut.rawValue)
        onGlobalShortcutChange?(usesGlobalShortcut)
    }

    public func pauseGlobalShortcuts(_ isPaused: Bool) {
        onGlobalShortcutChange?(usesGlobalShortcut && !isPaused)
    }

    public func setMenuBarContent(_ content: MenuBarContent) {
        menuBarContent = content
        defaults.set(content.rawValue, forKey: Self.menuBarContentKey)
    }

    public func setPlaysAlertSound(_ playsSound: Bool) {
        playsAlertSound = playsSound
        defaults.set(playsSound, forKey: Self.playsAlertSoundKey)
    }

    public func setWarnsBeforeEnd(_ warns: Bool) {
        warnsBeforeEnd = warns
        defaults.set(warns, forKey: Self.warnsBeforeEndKey)
    }

    public func setRemindsAfterBreak(_ reminds: Bool) {
        remindsAfterBreak = reminds
        defaults.set(reminds, forKey: Self.remindsAfterBreakKey)
    }

    public func setRemindsWhenPaused(_ reminds: Bool) {
        remindsWhenPaused = reminds
        defaults.set(reminds, forKey: Self.remindsWhenPausedKey)
    }

    public func setRemindsOfDueTasks(_ reminds: Bool) {
        remindsOfDueTasks = reminds
        defaults.set(reminds, forKey: Self.remindsOfDueTasksKey)
    }

    public func setSumsUpTheDay(_ sumsUp: Bool) {
        sumsUpTheDay = sumsUp
        defaults.set(sumsUp, forKey: Self.sumsUpTheDayKey)
    }

    public func setPausesWhenLocked(_ pauses: Bool) {
        pausesWhenLocked = pauses
        defaults.set(pauses, forKey: Self.pausesWhenLockedKey)
    }

    public func setKeepsScreenOn(_ keeps: Bool) {
        keepsScreenOn = keeps
        defaults.set(keeps, forKey: Self.keepsScreenOnKey)
    }

    public func setCoversScreenOnBreaks(_ covers: Bool) {
        coversScreenOnBreaks = covers
        defaults.set(covers, forKey: Self.coversScreenOnBreaksKey)
    }

    public func setPlaysFocusSound(_ plays: Bool) {
        playsFocusSound = plays
        defaults.set(plays, forKey: Self.playsFocusSoundKey)
    }

    public func setFocusSoundLevel(_ level: FocusSoundLevel) {
        focusSoundLevel = level
        defaults.set(level.rawValue, forKey: Self.focusSoundLevelKey)
    }

    public func setKeepsStreakOverWeekends(_ keeps: Bool) {
        keepsStreakOverWeekends = keeps
        defaults.set(keeps, forKey: Self.keepsStreakOverWeekendsKey)
    }

    public func setShowsFloatingTimer(_ shows: Bool) {
        guard shows != showsFloatingTimer else { return }
        showsFloatingTimer = shows
        defaults.set(shows, forKey: Self.showsFloatingTimerKey)
        onFloatingTimerChange?(shows)
    }

    public func setShowsLargeFloatingTimer(_ isLarge: Bool) {
        guard isLarge != showsLargeFloatingTimer else { return }
        showsLargeFloatingTimer = isLarge
        defaults.set(isLarge, forKey: Self.showsLargeFloatingTimerKey)
        onFloatingTimerSizeChange?(isLarge)
    }

    public func setUsesGlobalShortcut(_ uses: Bool) {
        guard uses != usesGlobalShortcut else { return }
        usesGlobalShortcut = uses
        defaults.set(uses, forKey: Self.usesGlobalShortcutKey)
        onGlobalShortcutChange?(uses)
    }
}
