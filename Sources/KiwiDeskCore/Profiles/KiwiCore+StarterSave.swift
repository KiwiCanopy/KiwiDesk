import Foundation

/// A user save onto the built-in Starter, refused (#3644 ▸
/// newcomers ruling 5). Structure for the GUI to narrate (#96);
/// `description` is the CLI's English.
public struct StarterSaveRefusal: Error, CustomStringConvertible {
    public init() {}

    public var description: String {
        "the Starter is built in, so saving can't change it; save "
            + "under a new name to keep your changes as a profile of "
            + "your own"
    }
}

/// A user save never writes the Starter (#3644 ▸ newcomers ruling
/// 5, as amended 2026-12-01): the one refusal the save doors take,
/// and the template a Save as New starts from while the Starter is
/// loaded. A Keep is no save and writes the Starter.
extension KiwiCore {
    /// Refuses a user save onto `profile` when it is the Starter.
    /// `persistProfile` and `overwriteProfile` call it.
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
        // The save claims the connected setup from the Starter.
        makeOwnCopy(&copy, named: name, keeping: liveFingerprints)
        copy.look = lookReference(forNew: copy.look)
        return copy
    }

    /// `copy` as a profile of the user's own named `name` — the
    /// transform every copy door shares (#82, #3644): a fresh id,
    /// so no per-Mac default or last used follows it (#3648), never
    /// the Starter (#485), and every setup released but `keeping`'s,
    /// its counts staying known and dormant, since a setup has one
    /// owner (#1530).
    func makeOwnCopy(
        _ copy: inout Profile,
        named name: String,
        keeping kept: [String]?
    ) {
        copy.name = name
        copy.id = .fresh()
        copy.isStarterSetup = false
        // A 0-screen source has no count to keep dormant (#335).
        guard !copy.knows(count: 0) else { return }
        for set in copy.monitorSets
        where kept.map({ !set.matches($0) }) ?? true {
            copy.release(set.monitors)
        }
    }
}
