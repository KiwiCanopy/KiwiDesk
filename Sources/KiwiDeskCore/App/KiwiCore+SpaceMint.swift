import Foundation

/// The number a new live Space takes (#1790): the smallest one
/// nothing already names — a live Space, a window that will come
/// back to a Space of that number, or a declaration a later apply
/// re-creates. The empty-display heal takes a number here, every New
/// Space a `T` name (profiles-space-holds.md ▸ A minted Space avoids
/// every name).
extension KiwiCore {
    func mintedSpaceNumber() -> SpaceID {
        SpaceID.smallestFreeNumber(among: unmintableSpaces)
    }

    /// The name a New Space takes (#4530): the lowest free of `T1`,
    /// `T2`, …, past the same taken names, so the numbers stay the
    /// profile's.
    func mintedTemporaryName() -> SpaceID {
        SpaceID.smallestFreeTemporary(among: unmintableSpaces)
    }

    private var unmintableSpaces: Set<SpaceID> {
        var taken = Set(state.workspaces.allSpaces.map(\.id))
        taken.formUnion(returningSpaces)
        taken.formUnion(profiles.active?.declaredSpaces ?? [])
        taken.formUnion(profiles.standard?.spaces ?? [])
        taken.formUnion(initDeclaredSpaces)
        // A number whose old shortcuts are still to go (#1827).
        taken.formUnion(state.owedShortcutDrops)
        // A heal seed's number, gone or not, so a New Space never
        // reads as the seed it replaced (#3807).
        taken.formUnion(healedSpaces.values)
        return taken
    }

    /// The `count` smallest numbers Settings may give new Spaces, in
    /// rising order: past `names`, the draft's own, and past every
    /// name a live mint avoids where the draft is `live`. A stored
    /// profile's draft is another arrangement, so there only
    /// `init.lua`'s Spaces, which every profile has, are avoided
    /// (#4152 ▸ lane 8).
    public func freeSpaceNumbers(
        _ count: Int,
        besides names: some Sequence<SpaceID>,
        live: Bool
    ) -> [SpaceID] {
        var taken = live ? unmintableSpaces : initDeclaredSpaces
        taken.formUnion(names)
        return (0..<count).map { _ in
            let next = SpaceID.smallestFreeNumber(among: taken)
            taken.insert(next)
            return next
        }
    }
}
