import Foundation

/// Which shown Spaces a Space switch still re-issues, the other side of
/// `StashDepartures`. A Space that came into view, or moved to another
/// area or screen, owes its windows' frames past the "already there"
/// check, since their echoes lag (#1488); one that stayed where it was
/// has no window in transition.
///
/// An arrival stays owed until a switch's settle has run its pass:
/// that pass sends again what an app dropped, and quick presses in
/// between must not spend it, nor one that took in a held settle.
struct SpaceArrivals {
    /// Where each shown Space was at the last pass.
    private(set) var shown: [SpaceID: PlacementID?] = [:]
    /// Arrived Spaces no settle has paid yet.
    private(set) var owed: Set<SpaceID> = []
    /// A settle asked for the next re-issuing pass, which may be held
    /// and run later.
    private(set) var settling = false

    /// The next re-issuing pass is a settle's.
    mutating func settles() { settling = true }

    /// Records the Spaces shown now and returns the ones that stayed
    /// in place and owe nothing. `switching` is a switch the user
    /// watches, whose own settle is still ahead.
    mutating func pass(
        shown now: [SpaceID: PlacementID?],
        reissuing: Bool,
        switching: Bool = false
    ) -> Set<SpaceID> {
        let arrived = Set(
            now.filter { shown[$0.key] != .some($0.value) }.keys
        )
        owed = owed.union(arrived).intersection(now.keys)
        shown = now
        let settled = Set(now.keys).subtracting(owed)
        if reissuing, settling {
            // One that arrives on this pass has its own settle ahead.
            if !switching { owed = arrived }
            settling = false
        }
        return settled
    }
}
