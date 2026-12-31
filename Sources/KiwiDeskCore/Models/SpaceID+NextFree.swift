import Foundation

extension SpaceID {
    /// Whether this is a name KiwiDesk gives a Space rather than one
    /// the user wrote, so it may stand in public text.
    var hasStandardName: Bool { Int(raw) != nil }

    /// The smallest positive number none of `ids` is called, so a
    /// minted Space is always reachable by a digit binding. Which
    /// ids are taken is `KiwiCore.mintedSpaceNumber`'s for a live
    /// mint (#1175, #1790); Settings' draft numbers come through
    /// `KiwiCore.freeSpaceNumbers` (#1531, #4152).
    public static func smallestFreeNumber(
        among ids: some Sequence<SpaceID>
    ) -> SpaceID {
        let taken = Set(ids.compactMap { Int($0.raw) })
        var number = 1
        while taken.contains(number) { number += 1 }
        return SpaceID(number)
    }

    /// The first number past the highest one `ids` holds — a held
    /// Space whose name is taken here takes it (#1507), so live
    /// `1–5` holding a screen's `3, 4, 5` numbers them `6, 7, 8`
    /// and a digit binding reaches them in order.
    public static func nextNumber(
        past ids: some Sequence<SpaceID>
    ) -> SpaceID {
        let highest = ids.compactMap { Int($0.raw) }.max() ?? 0
        return SpaceID(highest + 1)
    }
}
