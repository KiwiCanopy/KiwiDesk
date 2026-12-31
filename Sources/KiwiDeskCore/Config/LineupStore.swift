import Foundation

/// The live lineups (#3821 ruling 15): the live profile's, laid
/// under the session's `define_lineup` / `delete_lineup`, which
/// each config load declares anew. A profile apply replaces
/// `stored` alone, so a declaration outlives the load's re-apply;
/// only a keep that names one puts it in a file (`settle`, #4480).
/// Beside both stand the temporary lineups `new_lineup` made
/// (#4234), which no config load forgets.
public struct LineupStore: Equatable, Sendable {
    /// The live profile's lineups, as a Save captures them.
    public internal(set) var stored: [Lineup] = []
    /// Lineups `define_lineup` declared, in call order.
    public private(set) var defined: [Lineup] = []
    /// Names `delete_lineup` removed from `stored`.
    public private(set) var deleted: Set<String> = []
    /// Lineups `new_lineup` made (#4234), each over temporary Spaces,
    /// with no empty one: an entry goes with its last cell. Their
    /// names are no stored or declared lineup's.
    public private(set) var temporary: [Lineup] = []

    public init() {}

    /// What every reader sees: the configured lineups, then the
    /// temporary ones.
    public var effective: [Lineup] { configured + temporary }

    /// What a profile or the config names, in definition order: each
    /// stored lineup, or the declaration of its name in its place,
    /// then the new declarations; a deleted name is gone.
    public var configured: [Lineup] {
        var list = stored.compactMap { lineup -> Lineup? in
            if deleted.contains(lineup.name) { return nil }
            return defined.named(lineup.name) ?? lineup
        }
        for lineup in defined where list.named(lineup.name) == nil {
            list.append(lineup)
        }
        return list
    }

    /// Adds `lineup`, or replaces the one of its name; a temporary
    /// lineup's name goes through `declare(_:naming:)`.
    mutating func define(_ lineup: Lineup) {
        deleted.remove(lineup.name)
        if let index = defined.firstIndex(where: { $0.name == lineup.name }) {
            defined[index] = lineup
        } else {
            defined.append(lineup)
        }
    }

    /// Removes the lineup named `name`; false where none is.
    @discardableResult
    public mutating func delete(_ name: String) -> Bool {
        guard effective.named(name) != nil else { return false }
        defined.removeAll { $0.name == name }
        temporary.removeAll { $0.name == name }
        if stored.named(name) != nil { deleted.insert(name) }
        return true
    }

    /// A keep stored `lineup` under `name`, or its deletion (#4480):
    /// the session's word on it is the profile's now, or the next Save
    /// would undo it.
    mutating func settle(_ name: String, as lineup: Lineup?) {
        stored = stored.keeping(name, as: lineup)
        defined.removeAll { $0.name == name }
        deleted.remove(name)
    }

    /// Forgets the session's declarations: a config load's start.
    /// The temporary lineups stay, as their Spaces do (#4234).
    public mutating func resetSession() {
        defined = []
        deleted = []
    }

    /// Applies a writer's rewrite (a Space delete, a forgotten
    /// count) to every list alike.
    public mutating func rewrite(_ body: (inout [Lineup]) -> Void) {
        rewriteConfigured(body)
        rewriteTemporary(body)
    }

    /// An area merge's rewrite: a temporary cell follows its Space
    /// instead (`followSpaces`), so the merge drops none.
    mutating func rewriteConfigured(_ body: (inout [Lineup]) -> Void) {
        body(&stored)
        body(&defined)
    }

    /// The temporary lineups' one writer, so none stays empty.
    mutating func rewriteTemporary(_ body: (inout [Lineup]) -> Void) {
        body(&temporary)
        temporary.removeAll(where: \.cells.isEmpty)
    }
}
