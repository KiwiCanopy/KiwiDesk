import AppKit

extension KiwiCore {
    /// The bars `space` shows at rest, as if it were in use: its own
    /// chip lit, its own windows on the App Bar (#4528). Only a bar
    /// that is always visible there; one that hides by itself draws
    /// where it shares its edge with such a bar, as on the desk.
    /// A sticky window is listed in each Space it would go along to,
    /// though the picture draws it once. Nil without a screen or a
    /// bar. Records nothing live.
    public func spaceShelf(of space: SpaceID) -> SpaceShelf? {
        guard let placement = state.workspaces.placement(of: space),
            let screen = TilingEngine.screen(for: space, in: state)
        else { return nil }
        let shelves = asInUse(space) {
            var shown = shelfSettings(on: placement)
            shown.kiwishelf = Self.pictured(shown)
            let display = placement.display
            return restingShelves(
                of: placement,
                on: screen,
                wearing: shown,
                app: appBarContent(on: placement, settings: shown),
                // Not drawn, but its slot moves the bars beside it.
                pocket: placement
                    == state.workspaces.leadPlacement(of: display)
                    && pocketRests(on: display),
                namesWindow: true,
                drawn: \.drawnAtRest
            )
        }
        guard !shelves.isEmpty else { return nil }
        return SpaceShelf(
            bounds: tiler.visibleBounds(screen, for: space),
            shelves: shelves
        )
    }

    /// The shelf a still picture wears (ui-designer 2027-01-01): glass
    /// becomes its solid Fill, and one without a colour the black or
    /// white its items stand out from, as the overview's names have.
    /// A shelf without glass is drawn as it is.
    private static func pictured(_ settings: TilingSettings) -> KiwiShelf {
        guard LiquidGlassGate.rendered(glass: settings.kiwishelf.liquidGlass)
        else { return settings.kiwishelf }
        var settings = settings
        settings.kiwishelf = LiquidGlassGate.flat(settings.kiwishelf)
        return ShelfChipView.readable(
            settings.spaceBarLook,
            for: ShelfChipView.Face([])
        ).shelf
    }

    /// `read` over a state where `space` is in use on its own area.
    private func asInUse<Value>(
        _ space: SpaceID,
        _ read: () -> Value
    ) -> Value {
        guard state.workspaces.activeSpace != space else { return read() }
        var probe = state
        probe.workspaces.activate(space)
        // Its picture is drawn without KiwiVision's fill too.
        probe.visionFill.fill = nil
        if let focused = state.workspaces[space]?.focused {
            probe.workspaces.focus(focused, in: space)
        }
        return onProbe(probe, read)
    }
}
