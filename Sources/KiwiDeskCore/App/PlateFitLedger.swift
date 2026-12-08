import Foundation

/// The BSP plate fit's records (#3822): the Spaces a fit moved a
/// split in since the event in hand began, which that event's undo
/// carries, and the opens still owed one fit when their window's
/// floor corroborates inside the open's settle.
final class PlateFitLedger {
    /// An open whose window may still borrow once its minimum is
    /// learned: owed only while its Space's tiled order, session
    /// sizing and top undo step stay as the open left them, so a
    /// swap, a re-key or any act on the Space voids it.
    struct Open: Equatable {
        let space: SpaceID
        let at: Date
        let members: [WindowID]
        let ratios: SessionRatios
        /// The id of the Space's top undo step, nil where none.
        let step: UInt64?
    }

    /// Reset as each event begins, filled by every fit inside it.
    var eventFits: Set<SpaceID> = []
    /// The Spaces whose undo history sat at the arrangement their
    /// last fit found, so carrying the fit re-seats no stale step.
    var satAtFit: Set<SpaceID> = []
    /// Keyed by the opened window; an entry ends when it fits, when
    /// anything it was taken against changes, or past its bound.
    var opens: [WindowID: Open] = [:]
}
