import AppKit

/// The Space Bar's run, split from `KiwiCore+SpaceBarItems` for
/// the file size: one item per Space the display holds, the ones
/// its screen does not show collapsed to `inactive_content`
/// (#1683). Read from snapshotted state — no AX calls.
extension KiwiCore {
    /// The display's Spaces in profile order, each with its
    /// identifier and app glyphs. `hide_empty` drops empty
    /// spaces except the current one (it always stays — cold
    /// start must not collapse the strip).
    func spaceBarItems(
        display: DisplayID,
        style: SpaceBarLook
    ) -> [SpaceBarOverlay.Item] {
        // SHOWN, not focused: which Space this screen is
        // displaying. The presence and focus questions below
        // take the one active Space instead (#1214).
        spaceBarItems(
            of: state.workspaces.spaces(on: display),
            current: state.workspaces.currentSpace(on: display),
            style: style
        )
    }

    /// One area's Spaces (#3517 ruling 30), the Space it SHOWS
    /// drawn active. `holding` keeps the strip a resting pointer
    /// holds on the live bar.
    func spaceBarItems(
        placement: PlacementID,
        style: SpaceBarLook,
        holding: Bool = true
    ) -> [SpaceBarOverlay.Item] {
        spaceBarItems(
            of: state.workspaces.spaces(on: placement),
            current: state.workspaces.activeSpace(on: placement),
            style: style,
            holding: holding
        )
    }

    private func spaceBarItems(
        of spaces: [SpaceID],
        current: SpaceID?,
        style: SpaceBarLook,
        holding: Bool = true
    ) -> [SpaceBarOverlay.Item] {
        spaces
            .compactMap { id in
                guard let space = state.workspaces[id] else {
                    return nil
                }
                let content = spaceBarApps(
                    in: space,
                    style: style,
                    held: holding ? spaceBars.heldStrip(of: id) : nil
                )
                if style.hideEmpty, content.apps.isEmpty,
                    id != current
                {
                    return nil
                }
                var item = SpaceBarOverlay.Item(
                    space: id,
                    spaceGlyph: Self.spaceBarLabel(
                        identifier: spaceIdentifier(for: id),
                        mode: space.mode,
                        label: style.itemLabel
                    ),
                    apps: content.apps,
                    active: id == current,
                    before: content.before,
                    after: content.after,
                    drawn: content.drawn
                )
                let spaceState = spaceMarker(of: id)
                // Tiling off wins the slot (#3008, bars-space-items.md).
                item.marker =
                    isTilingOff(id)
                    ? .tilingOff(beside: spaceState)
                    : spaceState.map(SpaceBarItemView.Marker.init)
                // After the `hide_empty` verdict, which reads
                // the glyphs the collapse drops.
                return item.collapsed(to: style.inactiveContent)
            }
    }

    /// What names a Space item (#1535): its identifier, or its
    /// layout's symbol. Pure — the bar and the Bars preview both
    /// take it, so the preview cannot label a Space its own way.
    public static func spaceBarLabel(
        identifier: SpaceGlyph,
        mode: LayoutMode,
        label: SpaceBarStyle.ItemLabel
    ) -> SpaceGlyph {
        switch label {
        case .identifier: return identifier
        case .layout: return .symbol(mode.symbol)
        }
    }
}
