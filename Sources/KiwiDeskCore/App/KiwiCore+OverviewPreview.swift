import Foundation

extension KiwiCore {
    /// `space` as it would stand after `overviewDrop` of the same
    /// windows at the same slot, drawn with `focus` focused (#4528).
    /// Nil where the drop would change nothing and in a Space without
    /// tiling. Moves and records nothing live.
    public func overviewPreview(
        of windows: [WindowID],
        at slot: OverviewSlot?,
        in space: SpaceID,
        focusing focus: WindowID? = nil
    ) -> SpaceDesk? {
        guard state.placementMode(of: space) != .floating else { return nil }
        let going = overviewGoing(windows, at: slot, in: space).going
        let moves = going.contains {
            overviewLanding($0, at: slot, in: space) != .stays
        }
        guard moves else { return nil }
        let arriving = going.filter {
            state.workspaces.space(of: $0) != space
        }
        return onProbe(state) {
            _ = place(
                going,
                at: slot,
                in: space,
                follow: false,
                by: fileUnseen
            )
            return spaceDesk(of: space, focusing: focus)?
                .replacing(
                    floats: arriving.reduce(into: [:]) {
                        $0[$1] = reanchoredFrame($1, to: space)
                    }
                )
        }
    }

    /// The membership and the Space's focus a move verb writes, and
    /// what its retile writes after: no raise, no event and no pass.
    private func fileUnseen(
        _ window: WindowID,
        at slot: OverviewSlot?,
        in space: SpaceID,
        follow: Bool
    ) -> Bool {
        defer {
            // At each window, as the verb's retile: a float after a
            // tile would keep what the tile ended.
            state.retireEndedMaximize()
            settleAsRetiled(space)
        }
        guard state.workspaces.space(of: window) == space else {
            addFocusedToSpace(
                window,
                to: space,
                at: slot.map { .beside($0.target, $0.side) }
            )
            // As `settleFiling`; the verb gives a focus it takes into
            // an unshown Space back to the active one.
            if space == state.workspaces.activeSpace {
                state.workspaces.focus(window, in: space)
            } else {
                state.workspaces.stampFocus(window, in: space)
            }
            // An arrival fits plates (#3822).
            if tiledSpace(of: window) == space {
                writePlateFits(plateFits(in: space), in: space)
            }
            return true
        }
        guard let slot else { return true }
        let tiles = tilesInOrder
        state.workspaces.withSpace(space) {
            _ = $0.place(window, slot.side, slot.target, isTiled: tiles)
        }
        return true
    }
}

extension SpaceDesk {
    /// With the floats among its windows at `floats`' frames.
    fileprivate func replacing(floats: [WindowID: CGRect]) -> SpaceDesk {
        SpaceDesk(
            space: space,
            bounds: bounds,
            windows: windows.map { window in
                guard window.floating, let frame = floats[window.id] else {
                    return window
                }
                return Window(
                    id: window.id,
                    place: .shown(frame),
                    floating: true,
                    size: window.size,
                    focused: window.focused,
                    flow: window.flow
                )
            },
            marks: marks
        )
    }
}
