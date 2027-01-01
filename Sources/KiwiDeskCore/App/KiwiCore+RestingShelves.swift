import AppKit

/// An area's shelves as values, for a view that draws them itself
/// (`HostedShelfView`): the live bars' own plan, recording nothing.
extension KiwiCore {
    /// The shelves `placement` draws for the Space it shows, wearing
    /// `settings` as `shelfSettings(on:)` answered them, each edge
    /// with the bars `drawn` names. Empty where none draws.
    func restingShelves(
        of placement: PlacementID,
        on screen: NSScreen,
        wearing settings: TilingSettings,
        app: AppBarContent?,
        pocket: Bool,
        namesWindow: Bool,
        drawn: (ShelfEdge) -> Set<ShelfBar>
    ) -> [HostedShelfView.Shelf] {
        let look = settings.spaceBarLook
        let items = spaceBarContent(
            on: placement,
            style: look,
            holding: false
        )
        guard app != nil || items != nil else { return [] }
        // The bounds hook the drawn desk's region reads, so the
        // strips and the region come from one screen (#3777).
        let visible = tiler.visibleBounds(screen)
        let planned = shelfPlans(
            // A screen with no area record yet is one area.
            visible: state.workspaces[placement: placement].map {
                shelfFrame(of: $0, visible: visible, on: screen)
            } ?? visible,
            settings: settings,
            mode: shownMode(of: state.workspaces.activeSpace(on: placement)),
            spaceItems: items,
            lineup: spaceBarLineup(style: look),
            app: app,
            pocket: pocket,
            hover: [],
            drawn: drawn
        )
        let appBarShows = planned.contains {
            $0.resting.arrangement.app != nil
        }
        return planned.filter(\.drawsAny).map { plan in
            HostedShelfView.Shelf(
                strip: plan.strip,
                edge: plan.edge,
                shelf: settings.kiwishelf,
                sheen: settings.borderStyle.sheen,
                space: items.flatMap {
                    placedSpaceBar(
                        $0,
                        placement: placement,
                        plan: plan,
                        appBarShows: appBarShows,
                        style: look,
                        marks: stateMarkColors(in: settings),
                        namesWindow: namesWindow
                    )
                },
                app: app.flatMap {
                    placedBar($0, placement: placement, plan: plan)
                },
                divider: plan.arrangement.divider
            )
        }
    }
}
