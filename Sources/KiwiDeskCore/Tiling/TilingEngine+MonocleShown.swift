import Foundation

// MARK: - Monocle's shown-member hold (#881)

/// The anchor-hold half of monocle's `park` hide style, split
/// from `TilingEngine+Layout.swift` (350-line ceiling): while a
/// float holds the focus, the layout keeps showing the member
/// the user was on instead of re-deriving the shown member from
/// the array front and physically swapping windows under the
/// float. The stored map lives on `TilingEngine`
/// (`monocleShownMembers`, the `stashedFrames` precedent).
extension TilingEngine {
    /// The context anchor for one space, with the float-focus
    /// hold applied: when the anchor leaves the tiled set — a
    /// focused local float — the member last filed stands in,
    /// validated against membership at read time. A pure read;
    /// `recordMonocleShown` files it (#4001).
    /// Falls through to the raw anchor when nothing remembered
    /// survives. Monocle-only on purpose: scrolling's anchor
    /// drives a pan whose stability `scrollRest` already
    /// owns, and no other layout reads `context.focused`.
    func heldMonocleAnchor(
        _ anchor: WindowID?,
        space: Space,
        tiled: [WindowID]
    ) -> WindowID? {
        guard space.mode == .monocle else { return anchor }
        if let anchor, tiled.contains(anchor) { return anchor }
        if let held = monocleShownMembers[space.id],
            tiled.contains(held)
        {
            return held
        }
        return anchor
    }

    /// Files the member a Monocle input shows, for a recording pass
    /// or one the motion gate holds, never for a read (#4001).
    func recordMonocleShown(
        _ input: (space: Space, tiled: [WindowID], context: LayoutContext)
    ) {
        guard input.space.mode == .monocle,
            let shown = input.context.focused,
            input.tiled.contains(shown)
        else { return }
        monocleShownMembers[input.space.id] = shown
    }

    /// The same for a pass the motion gate holds (#804): the focus it
    /// answers is taken already, and a float may take the anchor
    /// before the owed pass runs.
    func recordMonocleShown(state: StateCoordinator) {
        for placement in visiblePlacements(state: state)
        where placement.space.mode == .monocle {
            recordMonocleShown(
                layoutInput(
                    state: state,
                    space: placement.space,
                    screen: placement.screen
                )
            )
        }
    }

    /// Moves the hold with a renumbered Space's members, or home
    /// with a held one's, where the returning arrangement's hold
    /// wins as its sizes do (#4001).
    func rekeyMonocleShown(space old: SpaceID, to new: SpaceID) {
        guard let shown = monocleShownMembers.removeValue(forKey: old)
        else { return }
        monocleShownMembers[new] = shown
    }

    /// Ends the hold with its Space: a reused number would show a
    /// member nobody chose (#4001).
    func forgetMonocleShown(space: SpaceID) {
        monocleShownMembers[space] = nil
    }

    /// Drops a destroyed window from the hold: WindowIDs are
    /// reused (#152/#158), so a stale entry could pin a future
    /// stranger as the shown member.
    public func forgetMonocleShown(_ id: WindowID) {
        monocleShownMembers = monocleShownMembers.filter {
            $0.value != id
        }
    }

    /// Migrates the hold across a native-tab rekey (#308),
    /// beside `rekeyStash` and `rekeySizeBound`: same on-screen
    /// window, new id.
    public func rekeyMonocleShown(
        oldID: WindowID,
        newID: WindowID
    ) {
        for (space, id) in monocleShownMembers
        where id == oldID {
            monocleShownMembers[space] = newID
        }
    }
}
