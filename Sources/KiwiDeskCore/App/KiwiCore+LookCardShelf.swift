import AppKit

/// The focused Space's shelf as one look picker card draws it
/// (#3777): the live bars' own plan and views, wearing the card's
/// look, at rest. A what-if pass like `lookCardDesk(wearing:)`: it
/// records nothing and never swaps `tiler.settings`.
extension KiwiCore {
    /// The shelves the focused Space's area would draw wearing
    /// `settings`, rendered by the live bar views over `desk` —
    /// `lookCardDesk(wearing:)` of the same settings, read in the
    /// same turn, whose screen it maps: both read the focused Space
    /// afresh. Nil without a focused Space or a screen, or where the
    /// look draws no bar.
    public func lookCardShelf(
        on desk: LookCardDesk,
        wearing settings: TilingSettings
    ) -> HostedShelfView? {
        guard let stored = activeSpace,
            let placementID = state.workspaces.placement(of: stored.id),
            let screen = TilingEngine.screen(for: stored.id, in: state)
        else { return nil }
        let shown = shelfSettings(on: placementID, wearing: settings)
        let shelves = restingShelves(
            of: placementID,
            on: screen,
            wearing: shown,
            app: appBarContent(on: placementID, settings: shown)
                .map(Self.namingApps),
            pocket: false,
            namesWindow: false,
            // An Auto bar shows as it would revealed, so the card
            // shows the look (owner, #3777); Hidden draws nothing.
            drawn: { $0.drawnAtRest.union($0.handled(hover: [])) }
        )
        guard !shelves.isEmpty else { return nil }
        let view = HostedShelfView(screen: desk.screen)
        view.draw(shelves)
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
