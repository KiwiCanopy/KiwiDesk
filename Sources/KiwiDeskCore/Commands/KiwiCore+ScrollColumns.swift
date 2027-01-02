import Foundation

/// The commands on a Scrolling row's shared columns (#4619), and the
/// one place the setting takes them away. `move_to_track` and
/// `track.swap` hand a Scrolling Space here.
extension KiwiCore {
    func sharesColumns(_ space: SpaceID) -> Bool {
        tiler.settings.resolvedScrolling(for: space).sharedTracks
    }

    /// The Space's row as columns, the sticky visitors included.
    func scrollColumns(of space: Space) -> [[WindowID]] {
        ColumnID.columns(
            of: state.effectiveTiledMembers(of: space),
            labels: space.sharedColumns
        )
    }

    /// Ends the shared columns of every Space whose setting is off:
    /// its row, the windows away from it and its undo steps alike, so
    /// none brings one back.
    func endUnsharedColumns() {
        for space in state.workspaces.allSpaces
        where space.mode == .scrolling && !sharesColumns(space.id) {
            if !space.sharedColumns.isEmpty {
                state.workspaces.withSpace(space.id) { $0.endColumns() }
            }
            state.forgetDepartedColumns(in: space.id)
            let id = space.id
            guard layoutHistory.history.holdsColumns(id) else { continue }
            layoutHistory.history.rebase { side, arrangement in
                guard side == id else { return arrangement }
                var bare = arrangement
                bare.sharedColumns = [:]
                return bare
            }
        }
    }

    /// `move_to_track` on a Scrolling Space.
    func moveToColumn(
        _ window: WindowID,
        delta: Int,
        in space: Space
    ) -> CommandResponse {
        guard sharesColumns(space.id) else {
            return refuseSharedColumns(window, in: space)
        }
        let isTiled = tilesInOrder
        let fresh = ColumnID()
        var moved = false
        state.workspaces.withSpace(space.id) {
            moved = $0.moveToColumn(
                window,
                delta: delta,
                fresh: fresh,
                isTiled: isTiled
            )
        }
        return settleColumns(moved, window, delta: delta, in: space)
    }

    /// `track.swap` on a Scrolling Space. It shares nothing, so it
    /// works with the setting off, where every column holds one.
    func swapColumn(
        _ window: WindowID,
        delta: Int,
        in space: Space
    ) -> CommandResponse {
        let isTiled = tilesInOrder
        var swapped = false
        state.workspaces.withSpace(space.id) {
            swapped = $0.swapColumns(window, delta: delta, isTiled: isTiled)
        }
        return settleColumns(swapped, window, delta: delta, in: space)
    }

    private func settleColumns(
        _ changed: Bool,
        _ window: WindowID,
        delta: Int,
        in space: Space
    ) -> CommandResponse {
        guard changed else {
            flashDeadEnd(
                window,
                direction: Self.direction(
                    delta,
                    horizontal: tiler.settings.resolvedScrolling(
                        for: space.id
                    ).axisIsHorizontal
                )
            )
            return .fail("no \(delta > 0 ? "next" : "prev") track of focus")
        }
        finishSwap(in: space)
        return .ok()
    }

    /// Whether `space`'s row may stretch its columns to fill the screen,
    /// more than one of them.
    func rowStretches(_ space: Space) -> Bool {
        let params = tiler.settings.resolvedScrolling(for: space.id)
        return params.fillWhenAlone && params.anchor.keepsRowOnScreen
            && scrollColumns(of: space).count > 1
    }

    func refuseShrinkWhileFilled(_ window: WindowID) {
        let drawn = flashRefusalPill(
            window,
            text: L(
                "scroll.pill.filled",
                "Stays this size to fill the screen"
            ),
            symbol: "arrow.left.and.right",
            announce: true
        )
        if drawn { soundRefusal() }
        keys.endGlide()
    }

    /// The pill a column command draws while the setting is off.
    func refuseSharedColumns(
        _ window: WindowID,
        in space: Space
    ) -> CommandResponse {
        let horizontal =
            tiler.settings.resolvedScrolling(for: space.id).axisIsHorizontal
        let drawn = flashRefusalPill(
            window,
            text: horizontal
                ? L(
                    "scroll.pill.shared_columns_off",
                    "Shared columns are off in this Space"
                )
                : L(
                    "scroll.pill.shared_rows_off",
                    "Shared rows are off in this Space"
                ),
            symbol: horizontal ? "rectangle.split.2x1" : "rectangle.split.1x2",
            announce: true
        )
        if drawn { soundRefusal() }
        return .fail("shared tracks are off in space \(space.id)")
    }
}
