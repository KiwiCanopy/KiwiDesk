import AppKit

/// The focused Space's shelf as one look picker card draws it
/// (#3777): the live bars' own plan and views, wearing the card's
/// look, at rest. A what-if pass like `lookCardDesk(wearing:)`: it
/// records nothing and never swaps `tiler.settings`.
extension KiwiCore {
    /// The shelves the focused Space's area would draw wearing
    /// `settings`, rendered by the live bar views over `desk` —
    /// `lookCardDesk(wearing:)` of the same settings, whose screen
    /// it maps. Nil without a focused Space or a screen, or where
    /// the look draws no bar.
    public func lookCardShelf(
        on desk: LookCardDesk,
        wearing settings: TilingSettings
    ) -> LookCardShelfView? {
        guard let stored = activeSpace,
            let placementID = state.workspaces.placement(of: stored.id),
            let screen = TilingEngine.screen(for: stored.id, in: state)
        else { return nil }
        // The bounds hook `lookCardDesk`'s region reads, so the
        // strips and the region come from one screen (#3777).
        let visible = tiler.visibleBounds(screen)
        let shown = shelfSettings(on: placementID, wearing: settings)
        let look = shown.spaceBarLook
        let app = appBarContent(on: placementID, settings: shown)
            .map(Self.namingApps)
        let items = spaceBarContent(on: placementID, style: look)
        guard app != nil || items != nil else { return nil }
        let planned = shelfPlans(
            // A screen with no area record yet is one area.
            visible: state.workspaces[placement: placementID].map {
                shelfFrame(of: $0, visible: visible, on: screen)
            } ?? visible,
            settings: shown,
            mode: shownMode(of: stored.id),
            spaceItems: items,
            app: app,
            pocket: false,
            hover: [],
            // An Auto bar shows as it would revealed, so the card
            // shows the look (owner, #3777); Hidden draws nothing.
            drawn: { $0.drawnAtRest.union($0.handled(hover: [])) }
        )
        let plans = planned.filter(\.drawsAny)
        guard !plans.isEmpty else { return nil }
        let view = LookCardShelfView(screen: desk.screen)
        for plan in plans {
            var sections: [ShelfOverlay.Section] = []
            if let items,
                let bar = placedSpaceBar(
                    items,
                    placement: placementID,
                    plan: plan,
                    appBarShows: planned.contains {
                        $0.resting.arrangement.app != nil
                    },
                    style: look
                )
            {
                // The segment names the app, never its window.
                var front = bar.frontApp
                front?.title = nil
                let overlay = SpaceBarOverlay()
                overlay.show(
                    items: bar.items,
                    frontApp: front,
                    strip: bar.strip,
                    style: bar.style,
                    stateMarkColors: stateMarkColors(in: shown)
                )
                view.keep(overlay)
                overlay.section.map { sections.append($0) }
            }
            if let app,
                let bar = placedBar(app, placement: placementID, plan: plan)
            {
                let overlay = AppBarOverlay()
                overlay.show(
                    items: bar.items,
                    activeIndex: bar.activeIndex,
                    strip: bar.strip,
                    style: bar.style,
                    capAxis: bar.capAxis,
                    space: bar.space
                )
                view.keep(overlay)
                overlay.section.map { sections.append($0) }
            }
            view.place(
                strip: plan.strip,
                edge: plan.edge,
                shelf: LiquidGlassGate.rendered(shown.kiwishelf),
                sheen: shown.borderStyle.sheen,
                sections: sections,
                divider: plan.arrangement.divider
            )
        }
        return view
    }

    /// `app` naming each item by its app, never its window: a card
    /// is a capture a user may share (#3719).
    static func namingApps(_ app: AppBarContent) -> AppBarContent {
        AppBarContent(
            space: app.space,
            style: app.style,
            groups: app.groups,
            items: app.items.map(\.namingApp)
        )
    }
}
