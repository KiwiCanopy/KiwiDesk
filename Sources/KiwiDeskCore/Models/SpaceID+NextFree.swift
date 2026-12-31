import Foundation

extension SpaceID {
    /// Whether the name is a number or a New Space's `T3` (#4530),
    /// which says nothing of the user's own, so it may stand in
    /// public text.
    var hasStandardName: Bool {
        Int(raw) != nil || temporarySeriesNumber != nil
    }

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

    /// The number in a name of the form `T3`, which New Space gives a
    /// temporary Space (#4530); nil for any other name, `T03` and
    /// `t3` included. It says which series a name is in, never
    /// whether the Space is temporary: a kept one keeps its name, so
    /// ask `KiwiCore.isTemporary`.
    var temporarySeriesNumber: Int? {
        guard raw.first == "T", let number = Int(raw.dropFirst()),
            number > 0, raw == "T\(number)"
        else { return nil }
        return number
    }

    /// The lowest of `T1`, `T2`, … that none of `ids` is called
    /// (#4530).
    static func smallestFreeTemporary(
        among ids: some Sequence<SpaceID>
    ) -> SpaceID {
        let taken = Set(ids.compactMap(\.temporarySeriesNumber))
        var number = 1
        while taken.contains(number) { number += 1 }
        return SpaceID("T\(number)")
    }

    /// The name a held Space called `id` moves to when `ids` claims
    /// its own (#1507): the lowest free `T` name for one of that
    /// series, kept or temporary (#4530), else the next number.
    static func renamed(
        _ id: SpaceID,
        past ids: some Sequence<SpaceID>
    ) -> SpaceID {
        id.temporarySeriesNumber == nil
            ? nextNumber(past: ids) : smallestFreeTemporary(among: ids)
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
