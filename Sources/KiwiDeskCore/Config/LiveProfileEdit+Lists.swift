import Foundation

/// The list moves a `LiveProfileEdit` makes in the file and in a draft
/// alike.
extension Array where Element == SpaceID {
    /// `self` with `id` placed after `after`, or first.
    func inserting(
        _ id: SpaceID,
        after: SpaceID?
    ) -> [SpaceID] {
        var list = filter { $0 != id }
        let found = after.flatMap { list.firstIndex(of: $0) }
        let index = found.map { $0 + 1 } ?? 0
        list.insert(id, at: index)
        return list
    }

    /// `self` with `id` moved behind `after`, or first; unchanged
    /// where either is not in it, as a draft that deleted one.
    func moving(_ id: SpaceID, after: SpaceID?) -> [SpaceID] {
        guard contains(id), after.map(contains) ?? true else { return self }
        return inserting(id, after: after)
    }
}

extension Array where Element == Lineup {
    /// `self` with `lineup` last; one of its name already there, a
    /// draft's own, stays.
    func adding(_ lineup: Lineup) -> [Lineup] {
        named(lineup.name) == nil ? self + [lineup] : self
    }

    func renaming(_ old: String, to new: String) -> [Lineup] {
        map { lineup in
            guard lineup.name == old else { return lineup }
            var lineup = lineup
            lineup.name = new
            return lineup
        }
    }

    /// The names of the lineups for as many screens as `name`'s, in
    /// order; empty where none has that name.
    public func peers(of name: String) -> [String] {
        guard let count = named(name)?.count else { return [] }
        return filter { $0.count == count }.map(\.name)
    }

    /// `self` with the peers `names` lists in its order, each other
    /// screen count's lineup where it was; unchanged where `names` is
    /// not exactly those peers.
    public func reordering(_ names: [String]) -> [Lineup] {
        let peers = names.first.map(peers(of:)) ?? []
        guard names != peers, names.count == peers.count,
            Set(names) == Set(peers)
        else { return self }
        var list = self
        let places = indices.filter { peers.contains(self[$0].name) }
        for (place, lineup) in zip(places, names.compactMap(named)) {
            list[place] = lineup
        }
        return list
    }

    /// `self` with `name` at `place` among its peers.
    func moving(_ name: String, to place: Int) -> [Lineup] {
        var order = peers(of: name)
        guard order.indices.contains(place) else { return self }
        order.removeAll { $0 == name }
        order.insert(name, at: place)
        return reordering(order)
    }
}

extension Profile {
    /// Renames a Space across everything this file keys by Space but
    /// its rules, shortcuts and gestures, which `carryRename` writes.
    mutating func renameSpace(_ old: SpaceID, to new: SpaceID) {
        spaces = orderedSpaces.map { $0 == old ? new : $0 }
        if let mode = spaceModes.removeValue(forKey: old) {
            spaceModes[new] = mode
        }
        if fallbackSpace == old { fallbackSpace = new }
        carryPins(renamed: [old: new])
        lineups?.renameSpace(from: old, to: new)
        settings.renameSpace(from: old, to: new)
    }
}

extension LiveProfileEdit {
    /// This edit in the names a draft gave its Spaces and lineups, so
    /// a move or a keep from outside finds the one the draft renamed
    /// (#4362, #4480).
    public func inNames(
        spaces: [SpaceID: SpaceID],
        lineups: [String: String]
    ) -> Self {
        switch self {
        case .moveSpace(let id, let after):
            return .moveSpace(
                spaces[id] ?? id,
                after: after.map { spaces[$0] ?? $0 }
            )
        case .moveLineup(let name, let place):
            return .moveLineup(lineups[name] ?? name, to: place)
        case .kept(let leaves):
            return .kept(leaves.inNames(spaces: spaces, lineups: lineups))
        case .settings, .addSpace, .removeSpace, .renameSpace,
            .renameLineup, .addLineup, .replaceSpaces, .lookWallpaper:
            return self
        }
    }
}
