import Foundation

/// A user save onto the built-in Starter, refused (#3644 ▸
/// newcomers ruling 5). Structure for the GUI to narrate (#96);
/// `description` is the CLI's English.
public struct StarterSaveRefusal: Error, CustomStringConvertible {
    public var description: String {
        "the starter setup is built in and no save overwrites it; "
            + "save under a new name"
    }
}

/// A user save never writes the Starter (#3644 ▸ newcomers ruling
/// 5): the one refusal every user-save door takes, and the template
/// a Save as New starts from while the Starter is loaded.
extension KiwiCore {
    /// Refuses a user save onto `profile` when it is the Starter.
    /// `persistProfile`, `overwriteProfile` and `keepLayouts` call
    /// it; `keep(paths:)` judges the same fact as
    /// `NotKeepable.builtInStarter`.
    func refuseStarterSave(_ profile: Profile) throws {
        if profile.isStarterSetup { throw StarterSaveRefusal() }
    }

    /// The loaded Starter's file as the user's own profile `name`:
    /// its rules and overrides carried, its identity dropped, and
    /// only the connected setup kept, which the save then claims
    /// from the Starter. Nil unless the Starter is loaded.
    func starterTemplate(named name: String) -> Profile? {
        guard profiles.activeIsStarterSetup,
            let current = profiles.currentName,
            var copy = try? profiles.read(name: current),
            copy.isStarterSetup
        else { return nil }
        copy.name = name
        copy.id = .fresh()
        copy.isStarterSetup = false
        // A setup has one owner (#1530): the other counts stay
        // known and dormant, as a copy's do.
        let live = liveFingerprints
        for set in copy.monitorSets where !set.matches(live) {
            copy.release(set.monitors)
        }
        copy.look = lookReference(forNew: copy.look)
        return copy
    }
}
