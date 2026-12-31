import Foundation
import Observation

public struct ShortcutsApp {
    let names: () async throws -> [String]
    let run: (String) async throws -> Void
    let runWhileQuitting: (String) -> Void

    public init(
        names: @escaping () async throws -> [String],
        run: @escaping (String) async throws -> Void,
        runWhileQuitting: @escaping (String) -> Void
    ) {
        self.names = names
        self.run = run
        self.runWhileQuitting = runWhileQuitting
    }
}

@MainActor
@Observable
public final class FocusShortcuts {
    public enum Moment: String, CaseIterable, Sendable {
        case start = "focusStartShortcut"
        case stop = "focusStopShortcut"
    }

    public enum Problem: Equatable, Sendable {
        case unreadableList
        case failed(String)
    }

    public private(set) var available: [String]?
    public private(set) var problem: Problem?
    private var chosen: [Moment: String]

    @ObservationIgnored private let app: ShortcutsApp
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var isFocusing = false
    @ObservationIgnored public private(set) var lastRun: Task<Void, Never>?

    public init(app: ShortcutsApp, defaults: UserDefaults) {
        self.app = app
        self.defaults = defaults
        chosen = Moment.allCases.reduce(into: [:]) { $0[$1] = defaults.string(forKey: $1.rawValue) }
    }

    public func name(for moment: Moment) -> String? {
        chosen[moment]
    }

    public func choose(_ name: String?, for moment: Moment) {
        chosen[moment] = name
        defaults.set(name, forKey: moment.rawValue)
        problem = nil
    }

    public func choices(for moment: Moment) -> [String] {
        let names = available ?? []
        guard let name = chosen[moment], !names.contains(name) else { return names }
        return [name] + names
    }

    public func refresh() async {
        do {
            let names = Set(try await app.names().filter { !$0.isEmpty })
            available = names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            if problem == .unreadableList { problem = nil }
        } catch {
            problem = .unreadableList
        }
    }

    public func update(isFocusing: Bool) {
        guard isFocusing != self.isFocusing else { return }
        self.isFocusing = isFocusing
        guard let name = chosen[isFocusing ? .start : .stop] else { return }
        lastRun = Task { [app, lastRun] in
            await lastRun?.value
            do {
                try await app.run(name)
                if problem == .failed(name) { problem = nil }
            } catch {
                problem = .failed(name)
            }
        }
    }

    public func stopBeforeQuitting() {
        guard isFocusing, let name = chosen[.stop] else { return }
        isFocusing = false
        app.runWhileQuitting(name)
    }
}
