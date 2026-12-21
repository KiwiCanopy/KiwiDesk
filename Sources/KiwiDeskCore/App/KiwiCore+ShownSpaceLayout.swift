import Foundation

/// What a Space bar draws of the Spaces (#4116): the connected
/// screens' areas, each Space's area, the shown Spaces and their
/// order. A split of a screen not connected, or an area's name,
/// moves none of it.
struct ShownSpaceLayout: Equatable {
    let areas: Set<PlacementID>
    let placements: [SpaceID: PlacementID]
    let shown: Set<SpaceID>
    let order: [SpaceID]
}

extension KiwiCore {
    var shownSpaceLayout: ShownSpaceLayout {
        let spaces = state.workspaces.allSpaces.map(\.id)
        var placed: [SpaceID: PlacementID] = [:]
        for id in spaces {
            placed[id] = state.workspaces.placement(of: id)
        }
        return ShownSpaceLayout(
            areas: Set(state.workspaces.allPlacements.map(\.id)),
            placements: placed,
            shown: state.workspaces.visibleSpaces,
            order: spaces
        )
    }

    /// Runs `body`; where it rearranged the Spaces and sent no
    /// `space_change` of its own, sends one at its end (#4116). Nests:
    /// inside another such door, the outermost alone sends. The check
    /// sits at the door, never in `emitSpaceChange` (#3845).
    func sendingSpaceChangeIfRearranged<T>(_ body: () -> T) -> T {
        if spaceHistory.rearrangementHeld { return body() }
        spaceHistory.rearrangementHeld = true
        let before = shownSpaceLayout
        let sent = spaceHistory.spaceChangesSent
        let result = body()
        spaceHistory.rearrangementHeld = false
        if spaceHistory.spaceChangesSent == sent,
            shownSpaceLayout != before
        {
            emitSpaceChange()
        }
        return result
    }
}
