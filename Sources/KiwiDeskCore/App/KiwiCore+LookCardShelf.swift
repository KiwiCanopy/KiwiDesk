import AppKit

/// The focused Space's shelf as one look picker card draws it
/// (#3777): the live bars' own plan and views, wearing the card's
/// look, at rest. A what-if pass like `lookCardDesk(wearing:)`: it
/// records nothing and never swaps `tiler.settings`.
extension KiwiCore {
    /// The shelves the focused Space's area would draw wearing
    /// `settings`, rendered by the live bar views into one
    /// panel-less view the size of the screen below the menu bar
    /// (`LookCardDesk.screen`). Nil without a focused Space or a
    /// screen, or where no bar draws at rest.
    public func lookCardShelf(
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
        let app = cardAppBar(
            appBarContent(on: placementID, settings: shown)
        )
        let items = spaceBarContent(on: placementID, style: look)
        guard app != nil || items != nil else { return nil }
        let plans = shelfPlans(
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
        .filter(\.drawsAny)
        guard !plans.isEmpty else { return nil }
        let view = LookCardShelfView(
            screen: Self.belowMenuBar(
                tiler.screenFrameAX(screen),
                visible: tiler.visibleBounds(screen)
            )
        )
        let marks = stateMarkColors(in: shown)
        for plan in plans {
            var sections: [ShelfOverlay.Section] = []
            if let items, let slot = plan.arrangement.space {
                var style = look
                style.alignment = slot.alignment
                let bar = SpaceBarOverlay()
                bar.show(
                    items: items,
                    frontApp: cardFrontApp(
                        plans: plans,
                        shows: app != nil,
                        style: look
                    ),
                    strip: plan.segment(slot),
                    style: style,
                    stateMarkColors: marks
                )
                view.keep(bar)
                bar.section.map { sections.append($0) }
            }
            if let app, let slot = plan.arrangement.app {
                var style = app.style
                style.alignment = slot.alignment
                let bar = AppBarOverlay()
                bar.show(
                    items: app.items,
                    activeIndex: appBarActiveIndex(of: app),
                    strip: plan.segment(slot),
                    style: style,
                    capAxis: plan.length,
                    space: app.space.id
                )
                view.keep(bar)
                bar.section.map { sections.append($0) }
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

    /// `shelfSettings(on:)` over `settings` rather than the live
    /// value: a look card's what-if shelf (#3719, #3777).
    func shelfSettings(
        on placement: PlacementID,
        wearing settings: TilingSettings
    ) -> TilingSettings {
        let key = areaKey(of: placement)
        return shelfSettings(
            key: key,
            tilingOff: tilingOffHidesShelf(on: placement),
            maximized: maximizes(
                key: key,
                shown: state.workspaces.activeSpace(on: placement),
                on: placement.display,
                settings: settings
            ),
            settings: settings
        )
    }

    /// The Space Bar's front-app segment where no App Bar rests in
    /// the area (#3359), naming the app, never its window (#3719).
    private func cardFrontApp(
        plans: [ShelfPlan],
        shows app: Bool,
        style: SpaceBarLook
    ) -> SpaceBarItemView.App? {
        let rests = plans.contains { $0.resting.arrangement.app != nil }
        guard !(app && rests),
            var front = frontApp(showing: activeSpace?.id, style: style)?
                .app
        else { return nil }
        front.title = nil
        return front
    }

    /// `app` naming each item by its app, never its window: a card
    /// is a capture a user may share (#3719).
    private func cardAppBar(_ app: AppBarContent?) -> AppBarContent? {
        guard let app else { return nil }
        return AppBarContent(
            space: app.space,
            style: app.style,
            groups: app.groups,
            items: app.items.map {
                AppBarOverlay.Item(
                    id: $0.id,
                    name: $0.name,
                    text: $0.name,
                    icon: $0.icon,
                    glyph: $0.glyph,
                    count: $0.count,
                    members: $0.members,
                    floating: $0.floating,
                    visibility: $0.visibility
                )
            }
        )
    }
}
