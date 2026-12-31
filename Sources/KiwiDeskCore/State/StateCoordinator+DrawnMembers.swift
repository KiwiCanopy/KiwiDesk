import Foundation

extension StateCoordinator {
    /// A Space's windows as a picture of it draws them, tiles below
    /// floats. A Space with tiling off places no tile (#3008).
    func drawnMembers(
        of space: Space
    ) -> (tiles: [WindowID], floats: [WindowID]) {
        let tiled = effectiveTiledMembers(of: space)
        let floats = floatingFocusCandidates(of: space)
        return placementMode(of: space) == .floating
            ? ([], tiled + floats) : (tiled, floats)
    }
}
