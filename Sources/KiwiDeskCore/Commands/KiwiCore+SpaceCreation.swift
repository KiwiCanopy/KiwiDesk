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
    /// write, which reads `spacePins`. A new one stands last, ahead of
    /// the held ones (#4530).
    func placeNewSpace(_ space: SpaceID, origin: SpaceCreationOrigin) {
        if state.workspaces[space] != nil,
            let area = actPlacement(of: space, origin: origin),
            let key = state.workspaces[placement: area]?.key
        {
            spacePins[space] = key.description
        }
        placeUnplacedSpaces()
        state.keepHeldLast()
    }

    /// Brings a Space a command names into being (#4530): in `layout`
    /// where the command says one, else in `set_new_space_mode`'s. One
    /// that exists keeps its layout. During a config load it is BSP, or
    /// `init.lua`'s own Spaces would start apart at a launch and at a
    /// reload. Every command door makes its Space here
    /// (`CommandSpaceSeamTests`), ahead of any write that would make it.
    func ensureCommandSpace(_ space: SpaceID, layout: LayoutMode?) {
        let unsaid = configLoading ? .bsp : appWide.newSpaceMode
        state.workspaces.ensureSpace(space, mode: layout ?? unsaid)
    }

    /// `KiwiDesk.set_new_space_mode(mode)` (#4530): app-wide and
    /// session-only, as every app-wide verb; no Space that exists
    /// changes.
    func setNewSpaceMode(_ args: [JSONValue]) -> CommandResponse {
        guard let raw = args.first?.stringValue,
            let mode = LayoutMode(rawValue: raw)
        else { return .expected(LayoutMode.self) }
        setAppWide(persisting: false) { $0.newSpaceMode = mode }
        return .ok()
    }

    /// The area `origin` pins `space` to, the one home of the rule
    /// `placeNewSpace` writes and `landingDisplay` answers: an act's
    /// area for a Space with no screen and no pin, outside a config
    /// load; nil otherwise. An act door reads `actArea` before it
    /// files, since the filing moves the focus it is read from.
    func actPlacement(
        of space: SpaceID,
        origin: SpaceCreationOrigin
    ) -> PlacementID? {
        guard case .act(let made) = origin, !configLoading,
            state.workspaces.display(of: space) == nil,
            spacePins[space] == nil
        else { return nil }
        return made ?? actArea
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
