import Foundation

/// The live lineups (#3821 ruling 15): the live profile's, laid
/// under the session's `define_lineup` / `delete_lineup`, which each
/// config load declares anew. A profile apply replaces `stored`
/// alone, so a declaration outlives the load's re-apply; nothing
/// here reaches a file.
public struct LineupStore: Equatable, Sendable {
    /// The live profile's lineups, as a Save captures them.
    public var stored: [Lineup] = []
    /// Lineups `define_lineup` declared, in call order.
    public private(set) var defined: [Lineup] = []
    /// Names `delete_lineup` removed from `stored`.
    public private(set) var deleted: Set<String> = []

    public init() {}

    /// What every reader sees, in definition order: each stored
    /// lineup, or the declaration of its name in its place, then the
    /// new declarations; a deleted name is gone.
    public var effective: [Lineup] {
        var list = stored.compactMap { lineup -> Lineup? in
            if deleted.contains(lineup.name) { return nil }
            return defined.named(lineup.name) ?? lineup
        }
        for lineup in defined where list.named(lineup.name) == nil {
            list.append(lineup)
        }
        return list
    }

    /// Adds `lineup`, or replaces the one of its name.
    public mutating func define(_ lineup: Lineup) {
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
        if stored.named(name) != nil { deleted.insert(name) }
        return true
    }

    /// Forgets the session's declarations: a config load's start.
    public mutating func resetSession() {
        defined = []
        deleted = []
    }

    /// Applies a writer's rewrite (a Space delete, an area merge) to
    /// the stored lineups and the declared ones alike.
    public mutating func rewrite(_ body: (inout [Lineup]) -> Void) {
        body(&stored)
        body(&defined)
    }
}
