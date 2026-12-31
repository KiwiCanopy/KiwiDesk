import Foundation

/// The one way a temporary Space is made next to another (#4530): the
/// bar menu's New Space and `new_lineup` make theirs here, so its name
/// and place are decided once.
extension KiwiCore {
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
        state.workspaces.ensureSpace(space)
        placeNewSpace(space, origin: .act(in: area))
        if let neighbor { state.placeSpace(space, after: neighbor) }
        return space
    }
}
