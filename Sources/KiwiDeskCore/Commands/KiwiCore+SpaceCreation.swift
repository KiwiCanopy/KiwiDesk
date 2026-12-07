import Foundation

/// Who brought a Space into being, which decides where it stays
/// (#3805): an act pins it where it was made, a declaration leaves
/// it to follow the main screen.
enum SpaceCreationOrigin: Equatable {
    /// A user's act: the bar's New Space, made in the `area` of the
    /// Space it was chosen beside, or a command naming a new id
    /// (`area` nil), made in the focused window's area, else the
    /// active Space's.
    case act(in: PlacementID?)
    /// A profile's or `init.lua`'s Space, or a call during a config
    /// load (`KiwiCore.configLoading`).
    case declaration
}

extension KiwiCore {
    /// The one door a new Space takes onto a screen (#3805,
    /// `SpaceCreationOriginTests`). A Space with no screen yet is
    /// pinned, for an act, to the area it was made in, then every
    /// unplaced Space is placed; a placed Space, a pinned one and a
    /// declaration are only placed. A call during a config load is a
    /// declaration whatever its origin. Pins before any profile
    /// write, which reads `spacePins`.
    func placeNewSpace(_ space: SpaceID, origin: SpaceCreationOrigin) {
        if case .act(let made) = origin, !configLoading,
            state.workspaces[space] != nil,
            state.workspaces.display(of: space) == nil,
            spacePins[space] == nil,
            let area = made ?? actArea,
            let key = state.workspaces[placement: area]?.key
        {
            spacePins[space] = key.description
        }
        placeUnplacedSpaces()
    }

    /// The area a command makes a Space in: the focused window's
    /// Space's, else the active Space's.
    var actArea: PlacementID? {
        let ws = state.workspaces
        let made =
            focusedWindowID.flatMap { ws.space(of: $0) }
            ?? ws.activeSpace
        return made.flatMap { ws.placement(of: $0) }
    }
}
