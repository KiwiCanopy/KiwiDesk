import Foundation

/// A save refused because the loaded profile's own values cannot be
/// read (#4519).
struct OwnValuesUnread: Error, CustomStringConvertible {
    let name: String
    let reason: String

    var description: String {
        "the loaded profile '\(name)' cannot be read, so its own values "
            + "cannot be saved; save under a new name (\(reason))"
    }
}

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
        for (key, leaf) in RuleReachTable<Bool>.tilingLeaves
        where keys.contains(key) {
            profile.settings.tiling[keyPath: leaf] =
                own.settings.tiling[keyPath: leaf]
        }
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

    /// What the file held cannot be named, so no reply does (#4519).
    func logRebuilt(_ name: String) {
        onLog("profiles: '\(name)' could not be read and was written anew")
    }

    /// The loaded profile as a save onto another existing one takes it,
    /// nil with none loaded. Half a source must not replace a good
    /// file, so one that cannot be read refuses the save (#4519).
    func loadedOwnValues() throws -> Profile? {
        guard let name = profiles.currentName else { return nil }
        do {
            return try profiles.read(name: name)
        } catch {
            throw OwnValuesUnread(name: name, reason: "\(error)")
        }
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
