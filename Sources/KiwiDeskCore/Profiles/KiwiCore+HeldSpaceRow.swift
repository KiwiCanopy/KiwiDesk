import Foundation

/// A renumbered held Space's row going home (#4422), split from
/// `KiwiCore+HeldSpaces.swift` for size (§2). Writes no `heldSpaces`.
extension KiwiCore {
    /// Whether held Space `id` is `space` under another number,
    /// about to go home whole: the restore leaves its members to
    /// `refileHeldSpaces`, which moves them as one row.
    func bringsRowHome(
        _ id: SpaceID,
        to space: SpaceID,
        declared: Set<SpaceID>,
        into arrangement: HeldOrigin.Arrangement
    ) -> Bool {
        guard let origin = state.heldSpaces[id] else { return false }
        return origin.name == space && !origin.isTemporary
            && returnsHome(origin, declared: declared, into: arrangement)
    }

    /// Readies held Space `id` for the move and answers the row
    /// `home` has once it is behind `home`'s own windows. Creates
    /// `home` where it is missing. The layout is `home`'s, so a held
    /// row of another one takes it first, as a return under its own
    /// name does.
    func rowComingHome(
        from id: SpaceID,
        to home: SpaceID
    ) -> SpaceArrangement? {
        state.workspaces.ensureSpace(home)
        guard let resident = state.workspaces[home] else { return nil }
        setSpaceMode(id, resident.mode, keepingSizes: true)
        guard let held = state.workspaces[id] else { return nil }
        return SpaceArrangement(resident, sessionSizes: .none).appending(
            SpaceArrangement(held, sessionSizes: .none),
            heading: state.localTiledMembers(of: held).first
                ?? held.windows.first
        )
    }

    /// Gives the moved members in `space` their row back; each move
    /// dropped its window's break and shares.
    func layRow(_ row: SpaceArrangement, in space: SpaceID) {
        var restored = false
        state.workspaces.withSpace(space) { restored = $0.restore(row) }
        if !restored {
            onLog("held space \(space.raw): columns not carried")
        }
    }
}
