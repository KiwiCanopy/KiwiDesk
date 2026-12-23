import AppKit

/// The Space Bar half of the bar refresh (`updateBars`,
/// `KiwiCore+Shelf`, #293): one bar per display, listing that
/// display's Spaces in profile order. Everything is read from
/// snapshotted state: no AX calls in bar building.
extension KiwiCore {
    /// The bar follows the active layer off the `layer_change`
    /// bus event — never a hook on the manager, which keeps one
    /// seam (#1169, #1168) — and its refresh carries the menu
    /// bar's mark with it (#1413). The layer item changes the
    /// Space Bar's need, so both bars refresh together.
    func wireSpaceBarLayerRefresh() {
        bus.addSink { [weak self] event, _ in
            guard event == .layerChange else { return }
            self?.updateBars()
        }
    }

    /// One area's bar in the segment the shelf gives it (#1517,
    /// #3517). The front app hides while an App Bar shows or rests
    /// as a handle in the area, on its edge or another (#1731,
    /// #3359): that bar already names every window.
    func placedSpaceBar(
        _ items: [SpaceBarOverlay.Item],
        lineup: SpaceBarLineup?,
        placement: PlacementID,
        plan: ShelfPlan,
        appBarShows: Bool,
        style: SpaceBarLook,
        marks: StateMarkColors,
        namesWindow: Bool
    ) -> SpaceBarManager.Bar? {
        guard let slot = plan.arrangement.space else { return nil }
        var placed = style
        placed.alignment = slot.alignment
        var front =
            appBarShows
            ? nil
            : frontApp(
                showing: state.workspaces.activeSpace(on: placement),
                style: style
            )
        // A look card's segment names the app alone (#3719).
        if !namesWindow { front?.app.title = nil }
        return SpaceBarManager.Bar(
            placement: placement,
            items: items,
            // The plan's own App Bar condition, so the cell stands
            // where its room was kept.
            lineup: lineup?.placed(
                besideAppBar: plan.resting.arrangement.app != nil,
                shelf: style.shelf
            ),
            frontApp: front?.app,
            frontWindow: front?.window,
            strip: plan.segment(slot),
            style: placed,
            stateMarkColors: marks
        )
    }

    /// The three marks' colours the Space Bar's badges take
    /// (#429, #2671).
    var stateMarkColors: StateMarkColors {
        stateMarkColors(in: tiler.settings)
    }

    /// The marks' colours `settings` wears, which a look card hands
    /// its own look (#3777).
    func stateMarkColors(in settings: TilingSettings) -> StateMarkColors {
        StateMarkColors(
            sticky: settings.stickyStyle.color,
            floating: settings.floatingStyle.color,
            pocket: settings.pocketStyle.color
        )
    }

    /// The front-app segment's content (#293 verdict 6): the
    /// focused window of the space this display currently
    /// shows. Nil while the toggle is off or nothing is
    /// focused — the segment then hides.
    ///
    /// Deliberately NOT filtered by `isTransientOverlay`, unlike
    /// the glyph strip below (#683): the segment answers "which
    /// app is in front", not "which windows does this Space
    /// hold". A popup that surfaces as an AX window belongs to
    /// the app the user is working in — the launcher class that
    /// would name a *different* app is never tracked at all
    /// (#448) — and the segment draws only that app's glyph and
    /// name, no state badge and no slot, so it says "Front app:
    /// Telegram" while a Telegram menu is open, which is true.
    /// Filtering here would instead hide the whole segment for
    /// as long as a menu is held open, re-laying the strip out
    /// on every right-click.
    ///
    /// What DOES stand down while an overlay holds focus is the
    /// focus TINT on the strip's glyphs — the overlay is not
    /// drawn, so no group contains `lastFocused`. That matches
    /// the focus ring, which #300 already suppresses for the
    /// same window; `SpaceBarOverlayFilterTests` pins both
    /// halves.
    ///
    /// Returns the window ALONGSIDE its render value: the
    /// painted bar records which window its segment is about, so
    /// the title-refresh gate can ask it instead of re-deriving
    /// this guard chain (`SpaceBarManager.showsTitle(of:)`).
    func frontApp(
        display: DisplayID,
        style: SpaceBarLook
    ) -> (window: WindowID, app: SpaceBarItemView.App)? {
        // SHOWN, not focused (#1214): the segment names what this
        // screen is displaying, which is the question this read
        // answers.
        frontApp(
            showing: state.workspaces.currentSpace(on: display),
            style: style
        )
    }

    /// The segment for `shown`, the Space a screen or one of its
    /// areas shows (#3517).
    func frontApp(
        showing shown: SpaceID?,
        style: SpaceBarLook
    ) -> (window: WindowID, app: SpaceBarItemView.App)? {
        guard style.showFrontApp,
            let current = shown,
            let space = state.workspaces[current],
            let focused = space.focused
        else { return nil }
        guard
            var app = spaceBarApp(
                group: [focused],
                space: space,
                style: style
            )
        else { return nil }
        // The segment IS the focused window, so it names that
        // window rather than repeating its app: an app already
        // shown by the icon beside it, and by every glyph in the
        // run. Nil leaves `layoutFrontName` on the app-name
        // fallback, which is what an empty title (#160) wants.
        //
        // Deliberately NOT edge-aware. A vertical bar draws no
        // front name (`layoutFrontName` returns early, and
        // `frontExtent` measures nothing) but it still ANNOUNCES
        // one: the segment's accessibility label is built from
        // this title on every edge
        // (`SpaceBarOverlay+FrontApp`). Resolving the edge here
        // would silence VoiceOver on a vertical bar to save a
        // string nobody pays for. The refresh gate keeps the
        // announced title current instead, which is why
        // `SpaceBarManager.showsTitle(of:)` does not gate on the
        // edge either (review 2026-08-20).
        let title = state.windows[focused]?.title ?? ""
        app.title =
            title.isEmpty
            ? nil
            : AppBarStyle.cappedTitle(
                title,
                to: style.resolvedFrontAppTitleCap
            )
        return (window: focused, app: app)
    }
}
