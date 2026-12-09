import Foundation

/// The Spaces a profile declares, and their display order.
extension Profile {
    /// All spaces declared across ordered list, modes, or pins.
    public var declaredSpaces: Set<SpaceID> {
        var all = Set(spaces)
        all.formUnion(spaceModes.keys)
        all.formUnion(spaceMonitorMap.spaces)
        return all
    }

    /// Authoritative display order with unlisted declared spaces appended.
    public var orderedSpaces: [SpaceID] {
        if spaces.isEmpty {
            return SpaceID.numericLexicalSorted(
                Array(declaredSpaces)
            )
        }
        let stored = Set(spaces)
        let extra = declaredSpaces.subtracting(stored)
        return spaces
            + SpaceID.numericLexicalSorted(Array(extra))
    }

    /// Drops the pins and the lineup cells (#3821 ruling 4) of
    /// every Space the profile no longer lists, whatever their
    /// count: a Save's draft holds one count's pins, so a Space it
    /// removed would come back by another count's
    /// (#3644, #68). A profile listing no Space keeps them all. A
    /// writer adding a Space lists it in `spaces`, never by its pin
    /// alone, or the next Save at another count drops it.
    mutating func unpinUnlisted() {
        guard !spaces.isEmpty else { return }
        let listed = Set(spaces).union(spaceModes.keys)
        for space in Array(spaceMonitorMap.spaces)
        where !listed.contains(space) {
            unpinAll(space)
        }
        for space in Set(lineups?.flatMap(\.cells.values) ?? [])
        where !listed.contains(space) {
            lineups?.removeSpace(space)
        }
    }
}
