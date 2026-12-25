import Foundation

/// What `init.lua` or the command line set for this session (#4167),
/// nil where the stored value holds. It never reaches the file; on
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
        self.loading = nil
        hasLoaded = true
        isUnknown = false
    }

    /// Sets one, for the load that runs or at once.
    mutating func set(_ edit: (inout ClipboardOverrides) -> Void) {
        guard var next = loading else { return edit(&inForce) }
        edit(&next)
        loading = next
    }

    /// The user chose a stored value over the one in force.
    mutating func drop(_ change: ClipboardSettingChange) {
        inForce.drop(change)
    }
}
