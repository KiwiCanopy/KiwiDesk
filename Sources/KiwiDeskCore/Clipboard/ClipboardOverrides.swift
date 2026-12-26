import Foundation

/// What `init.lua` set for this session (#4167), nil where the
/// stored value holds. It never reaches the file; on
/// and off alone has no entry here (`ClipboardOverridesTests` ▸
/// `parity`).
struct ClipboardOverrides: Equatable, Sendable {
    var removeAfter: ClipboardSettings.RemoveAfter?
    var historyLimit: Int?
    var skipLargerThan: Int?
    var mergeWithin: TimeInterval?
    var skipApps: [String]?
    var recordsRemoteCopies: Bool?

    func over(_ stored: ClipboardSettings) -> ClipboardSettings {
        var out = stored
        if let removeAfter { out.removeAfter = removeAfter }
        if let historyLimit { out.historyLimit = historyLimit }
        if let skipLargerThan { out.skipLargerThan = skipLargerThan }
        if let mergeWithin { out.mergeWithin = mergeWithin }
        if let skipApps { out.skipApps = skipApps }
        if let recordsRemoteCopies {
            out.recordsRemoteCopies = recordsRemoteCopies
        }
        return out
    }

    mutating func set(_ change: ClipboardSettingChange) {
        switch change.clamped {
        case .removeAfter(let value): removeAfter = value
        case .historyLimit(let value): historyLimit = value
        case .skipLargerThan(let value): skipLargerThan = value
        case .mergeWithin(let value): mergeWithin = value
        case .skipApps(let value): skipApps = value
        case .recordsRemoteCopies(let value): recordsRemoteCopies = value
        }
    }

    /// The user stored `change`, so the session's own value goes.
    mutating func drop(_ change: ClipboardSettingChange) {
        switch change {
        case .removeAfter: removeAfter = nil
        case .historyLimit: historyLimit = nil
        case .skipLargerThan: skipLargerThan = nil
        case .mergeWithin: mergeWithin = nil
        case .skipApps: skipApps = nil
        case .recordsRemoteCopies: recordsRemoteCopies = nil
        }
    }
}

/// The overrides across config loads: a load fills a set of its own,
/// which takes over whole once `init.lua` has run. One that failed
/// changes nothing, or a limit it had raised would fall back to the
/// stored one and the next cleanup delete what it kept.
struct ClipboardOverrideLoads {
    private(set) var inForce = ClipboardOverrides()
    /// What the last whole load set. A choice of the user's ends its
    /// value in force, and the next load brings it back.
    private(set) var declared = ClipboardOverrides()
    private var loading: ClipboardOverrides?
    private var hasLoaded = false
    /// `init.lua` failed and has not run whole since the launch, so
    /// its limits and skipped apps are not known.
    private(set) var isUnknown = false

    mutating func begin() { loading = .init() }

    mutating func abandon() {
        loading = nil
        if !hasLoaded { isUnknown = true }
    }

    /// Nothing for a load that was abandoned.
    mutating func finish() {
        guard let loading else { return }
        inForce = loading
        declared = loading
        self.loading = nil
        hasLoaded = true
        isUnknown = false
    }

    /// Sets one for the load that runs, or at once: a callback that
    /// `init.lua` left may run after `finish`.
    mutating func set(_ change: ClipboardSettingChange) {
        guard loading != nil else {
            declared.set(change)
            return inForce.set(change)
        }
        loading?.set(change)
    }

    /// Whether `init.lua` sets what `change` changes.
    func declares(_ change: ClipboardSettingChange) -> Bool {
        var others = declared
        others.drop(change)
        return others != declared
    }

    /// The user chose a stored value over the one in force.
    mutating func drop(_ change: ClipboardSettingChange) {
        inForce.drop(change)
    }
}
