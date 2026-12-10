import Foundation

/// `focus_space_or_lineup_last` (#3821 rulings 11, 24): reverts the
/// last switch, a Space's or a lineup's, in one pass. The revert is
/// a switch itself, so the next press goes forward again.
extension KiwiCore {
    static let focusSpaceOrLineupLastCommand = "focus_space_or_lineup_last"

    func focusSpaceOrLineupLast() -> CommandResponse {
        noteSpaceVisits()
        let workspaces = state.workspaces
        let spaces = workspaces.allPlacements.map(\.id).compactMap { area in
            spaceHistory.lastSwitch.before[area].flatMap { space in
                space != workspaces.activeSpace(on: area)
                    && workspaces.laysOut(space, in: area) ? space : nil
            }
        }
        guard !spaces.isEmpty else {
            bumpAtSpaceEnd(-1)
            return .fail("no last Space or lineup to show")
        }
        let focus = focusReverted(with: spaces)
        if let lineup = spaceHistory.lastSwitch.lineupBefore {
            lineupHistory.willShow(lineup)
        }
        switchSpace(
            to: focus,
            warp: focus != workspaces.activeSpace,
            alsoShowing: spaces.filter { $0 != focus }
        )
        return .ok()
    }

    /// The Space focused before the last switch, where it is on
    /// screen once `spaces` are; else the focus stays in its area.
    private func focusReverted(with spaces: [SpaceID]) -> SpaceID {
        let workspaces = state.workspaces
        if let left = spaceHistory.lastSwitch.focusBefore {
            if spaces.contains(left) { return left }
            if let area = workspaces.placement(of: left),
                workspaces.activeSpace(on: area) == left,
                !spaces.contains(where: {
                    workspaces.placement(of: $0) == area
                })
            {
                return left
            }
        }
        return focusStaying(among: spaces)
    }
}
