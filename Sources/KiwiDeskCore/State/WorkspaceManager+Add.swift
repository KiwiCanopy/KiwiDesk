import Foundation

/// The arrivals a layout's own rule places.
extension WorkspaceManager {
    /// Adds window directly beside a member, else at the end (#4528).
    mutating func add(
        _ window: WindowID,
        to id: SpaceID,
        _ side: NeighborSide,
        _ neighbor: WindowID,
        isTiled: (WindowID) -> Bool
    ) {
        remove(window)
        withSpace(id) {
            $0.place(window, side, neighbor, isTiled: isTiled)
            $0.insert(window, after: nil)
        }
    }

    /// Adds window to the column of a member, beside it, else at the
    /// end (#4619).
    mutating func add(
        _ window: WindowID,
        to id: SpaceID,
        sharing neighbor: WindowID,
        _ side: NeighborSide
    ) {
        remove(window)
        let fresh = ColumnID()
        withSpace(id) {
            $0.join(window, side, neighbor, fresh: fresh)
            $0.insert(window, after: nil)
        }
    }

    /// Adds window to track layout (#128, #437).
    public mutating func add(
        _ window: WindowID,
        to id: SpaceID,
        trackRule: TrackParams.NewWindowTrack,
        trackPosition: SpawnPlacement,
        spillCapacity: Int?,
        trackCap: Int,
        isTiled: (WindowID) -> Bool
    ) {
        remove(window)
        ensureSpace(id)
        withSpace(id) {
            $0.insertIntoTrack(
                window,
                rule: trackRule,
                position: trackPosition,
                spillCapacity: spillCapacity,
                trackCap: trackCap,
                isTiled: isTiled
            )
        }
    }

    /// Adds window to the focused column of a Scrolling row (#4619).
    mutating func add(
        _ window: WindowID,
        toFocusedColumnOf id: SpaceID,
        position: SpawnPlacement,
        isTiled: (WindowID) -> Bool
    ) {
        remove(window)
        ensureSpace(id)
        let fresh = ColumnID()
        withSpace(id) {
            $0.insertIntoFocusedColumn(
                window,
                position: position,
                fresh: fresh,
                isTiled: isTiled
            )
        }
    }
}
