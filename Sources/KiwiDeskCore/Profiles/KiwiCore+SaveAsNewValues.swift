import Foundation

/// The own values a Save as New takes from the profile it was made
/// from (#4509). Stored values alone: one a command set for the
/// session is `keep_settings`' to store (#4461).
extension KiwiCore {
    /// Gives the new profile `name` the own values `source` stores now,
    /// adopting nothing: Settings calls it once its Save wrote the
    /// page's edits to `source`, ahead of the renames. `tiling` names
    /// the tiling-off values that Save wrote (#4513): the new file took
    /// the others from live, a session value included.
    public func carryOwnValues(
        from source: String,
        to name: String,
        tiling keys: Set<String> = []
    ) throws {
        guard let own = ownValueSource(source) else { return }
        let stored = try profiles.read(name: name)
        var profile = stored
        profile.takeOwnValues(of: own)
        profile.settings.tiling.take(keys, of: own.settings.tiling)
        guard profile != stored else { return }
        try profiles.write(profile)
        refreshConfigIssues()
        refreshStructuredOverrides(keys: true)
        guard !keys.isEmpty, profiles.currentName == name else { return }
        var startMoved = false
        followTilingToggle(
            profile.settings.tiling,
            startMoved: &startMoved
        )
        if startMoved { retile(pass: .apply) }
    }

    /// `name`'s file, nil where there is none to take values from. One
    /// that cannot be read never blocks the save.
    func ownValueSource(_ name: String?) -> Profile? {
        guard let name else { return nil }
        do {
            return try profiles.read(name: name)
        } catch {
            onLog(
                "profiles: the new profile takes no values from "
                    + "'\(name)': \(error)"
            )
            return nil
        }
    }
}

extension TilingToggleSettings {
    /// Takes the own values behind the reach table's `keys` from
    /// `other`, nil where it follows the shared one.
    fileprivate mutating func take(
        _ keys: Set<String>,
        of other: TilingToggleSettings
    ) {
        typealias Table = RuleReachTable<Bool>
        if keys.contains(Table.tilingStartKey) { start = other.start }
        if keys.contains(Table.offHidesBordersKey) {
            offHidesBorders = other.offHidesBorders
        }
        if keys.contains(Table.offHidesBarsKey) {
            offHidesBars = other.offHidesBars
        }
    }
}
