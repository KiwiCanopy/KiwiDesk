import Foundation

/// `focus_space_temporary` (#4530): one key for the Spaces no digit
/// reaches. From any other Space it goes to the temporary one used
/// last, from a temporary one to the next in the live order, and with
/// none it makes one.
extension KiwiCore {
    static let temporaryStepCommand = "focus_space_temporary"

    /// The temporary Spaces the step goes through, on every screen, in
    /// the live order: never by the number in a name. A heal's seed
    /// stands in for a profile's Space, so it is none of them.
    var steppedTemporarySpaces: [SpaceID] {
        let seeds = standingHealSeeds
        return liveTemporarySpaces.filter {
            !seeds.contains($0) && state.workspaces.placement(of: $0) != nil
        }
    }

    func focusTemporarySpace() -> CommandResponse {
        guard !configLoading else {
            return .fail(
                "\(Self.temporaryStepCommand) runs from a shortcut or an "
                    + "event, never while the config loads"
            )
        }
        // With no arrangement live nothing is temporary, so each press
        // would make one more.
        guard liveHome != nil else {
            return .fail(NewLineupRefusal.noArrangement.description)
        }
        noteSpaceVisits()
        let spaces = steppedTemporarySpaces
        guard !spaces.isEmpty else { return newSpace() }
        let current = state.workspaces.activeSpace
        let target: SpaceID
        if let current, let at = spaces.firstIndex(of: current) {
            target = spaces[(at + 1) % spaces.count]
        } else {
            target =
                spaceHistory.trails.last(
                    under: .allScreens,
                    shown: current,
                    reachable: spaces.contains
                ) ?? spaces[0]
        }
        guard target != current else {
            bumpAtSpaceEnd(1)
            return .fail("no other temporary Space")
        }
        switchSpace(to: target, warp: true)
        return .ok(.object(["space": .string(target.raw)]))
    }
}
