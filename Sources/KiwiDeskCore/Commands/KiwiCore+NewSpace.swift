import Foundation

/// `new_space` (#4530) and the one way a temporary Space is made next
/// to another: the verb, the bar menu's New Space and `new_lineup`
/// all make theirs here, so its place is decided once.
extension KiwiCore {
    static let newSpaceCommand = "new_space"

    /// Makes a Space with the next free `T` name in `neighbor`'s area,
    /// right behind it. Runs no pass: the caller shows the Space or
    /// lays out. Nil where `neighbor` is on no connected screen.
    func makeSpace(beside neighbor: SpaceID) -> SpaceID? {
        guard let area = state.workspaces.placement(of: neighbor) else {
            return nil
        }
        return makeSpace(in: area, beside: neighbor)
    }

    /// `makeSpace(beside:)` in a known area; last where the area shows
    /// no Space to stand next to.
    func makeSpace(
        in area: PlacementID,
        beside neighbor: SpaceID?
    ) -> SpaceID {
        let space = mintedTemporaryName()
        ensureCommandSpace(space, layout: nil)
        placeNewSpace(space, origin: .act(in: area))
        if let neighbor { state.placeSpace(space, after: neighbor) }
        return space
    }

    /// Makes one next to the current Space and goes there.
    func newSpace() -> CommandResponse {
        guard !configLoading else {
            return .fail(
                "new_space runs from a shortcut or an event, "
                    + "never while the config loads"
            )
        }
        // Never the focused window's: a sticky one lives elsewhere.
        guard let current = state.workspaces.activeSpace,
            let space = makeSpace(beside: current)
        else {
            return .fail("no Space is on a connected screen")
        }
        switchSpace(to: space, warp: true)
        return .ok(.object(["space": .string(space.raw)]))
    }
}
