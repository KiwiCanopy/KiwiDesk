import AppKit

extension KiwiCore {
    /// `space` as it stands, or as it would look with `focus`
    /// focused: the ask of a search match or an arrow step (#4528).
    /// Reads and records nothing live. Only the Space in use is drawn
    /// with KiwiVision's fill. A plate opens for `focus`, or for the
    /// window in use; another Space's own focus stays plated, as on
    /// a second screen. Nil for an unknown Space or one without a
    /// screen.
    public func spaceDesk(
        of space: SpaceID,
        focusing focus: WindowID? = nil
    ) -> SpaceDesk? {
        let state = focus.map { focusing($0, on: space) } ?? self.state
        guard let stored = state.workspaces[space],
            let screen = TilingEngine.screen(for: space, in: state)
        else { return nil }
        let laid = tiler.spaceDeskLayout(
            of: stored,
            on: screen,
            state: state
        )
        let members = state.drawnMembers(of: stored)
        let focused = focus ?? appBarFocused(of: stored)
        // `restoreMaximizedZOrder`'s place: over the tiles, under floats.
        let filled = state.maximizedWindow(of: stored)
        let tiles =
            (members.tiles.filter { $0 != filled }
            + members.tiles.filter { $0 == filled }).compactMap { id in
                place(of: id, in: laid).map { (id, $0, false) }
            }
        let loosened = members.floats.compactMap { id in
            floatPlace(of: id, in: laid, on: stored).map { (id, $0, true) }
        }
        let windows = (tiles + loosened).map { id, place, floating in
            SpaceDesk.Window(
                id: id,
                place: place,
                floating: floating,
                size: self.state.windows[id]?.frame.size ?? .zero,
                focused: id == focused,
                // A visitor has no place in this Space's order.
                flow: state.workspaces.space(of: id) == space
                    ? laid.flows[id] : nil
            )
        }
        return SpaceDesk(
            space: space,
            bounds: tiler.visibleBounds(screen, for: space),
            windows: windows.filter { !$0.focused }
                + windows.filter(\.focused),
            marks: laid.marks
        )
    }

    /// A copy of the state with `focus` written where `focusWindow`
    /// writes it, a Maximize that ends or follows settled.
    private func focusing(
        _ focus: WindowID,
        on space: SpaceID
    ) -> StateCoordinator {
        var probe = state
        probe.workspaces.focus(
            focus,
            in: state.workspaces.space(of: focus) ?? space
        )
        probe.retireEndedMaximize()
        return probe
    }

    private func place(
        of id: WindowID,
        in laid: SpaceDeskLayout
    ) -> SpaceDesk.Place? {
        if let cell = laid.plates[id] { return .plate(cell) }
        if laid.behind.contains(id) { return .behind }
        return laid.frames[id].map(SpaceDesk.Place.shown)
    }

    /// A float's place: its Maximize's fill, the frame it returns to
    /// where that ended, else the frame it would show. One whose
    /// only known frame is the park corner is centred, as
    /// `recoverStrandedFloats` would place it; a tile the layout
    /// parked before tiling went off stays hidden (#3008).
    private func floatPlace(
        of id: WindowID,
        in laid: SpaceDeskLayout,
        on space: Space
    ) -> SpaceDesk.Place? {
        if let filled = laid.frames[id] { return .shown(filled) }
        guard let window = state.windows[id] else { return nil }
        if let saved = state.maximizedFloatReturn[id],
            let home = returnFrame(saved, of: window)
        {
            return .shown(home)
        }
        let frame = wouldBeFrame(of: window)
        guard tiler.looksStashed(frame) else { return .shown(frame) }
        guard
            EffectiveFloat.applies(
                isFloating: window.isFloating,
                mode: space.mode
            )
        else { return .behind }
        guard let region = floatBounds(on: space.id)
        else { return .shown(frame) }
        return .shown(
            FloatRecovery.centredAtSize(frame.size, in: region)
        )
    }
}
