import KiwiDeskCore

/// Labels and help of Scrolling's column rows (#4619).
extension LayoutHelp {
    @MainActor static var sharedTracksLabel: String {
        L(
            "scroll_grid.shared_tracks",
            "Windows can share a column or row"
        )
    }

    @MainActor static var sharedTracks: String {
        L(
            "scroll_grid.shared_tracks.help",
            "Windows in one column split its height; windows in one "
                + "row split its width. Those that don't fit wait "
                + "behind a count like “+2”. When off, every window "
                + "gets a column or row of its own, in the same order."
        )
    }

    @MainActor static var scrollPosition: String {
        L(
            "scroll_grid.position.help",
            "Where a new column or row goes: %1$@, %2$@, or right "
                + "before or after the focused one. A window that "
                + "opens in the focused column or row takes that "
                + "place among the windows there.",
            L("placement.first", "First"),
            L("placement.last", "Last")
        )
    }

    @MainActor static var fillScreenLabel: String {
        L(
            "scroll_grid.fill_screen",
            "Fill the screen when there's room"
        )
    }

    @MainActor static var fillScreen: String {
        L(
            "scroll_grid.fill_screen.help",
            "When on, a single column or row fills the screen. With "
                + "%1$@ set to %2$@, several that leave room stretch "
                + "to fill it too. When off, each keeps its set size.",
            L("scroll_grid.focus_anchor", "Focus anchor"),
            ScrollAnchorLabel.text(for: .follow, isVertical: false)
        )
    }

    /// What a fixed anchor leaves of the fill, nil where nothing is
    /// left out or the switch is off.
    @MainActor static func fillScreenLimit(
        _ params: ScrollingParams
    ) -> String? {
        guard params.fillWhenAlone, !params.anchor.keepsRowOnScreen
        else { return nil }
        let vertical = !params.axisIsHorizontal
        let anchor = ScrollAnchorLabel.text(
            for: params.anchor,
            isVertical: vertical
        )
        return vertical
            ? L(
                "scroll_grid.fill_screen.single_row",
                "With the focus anchor on %1$@, only a single row "
                    + "fills the screen.",
                anchor
            )
            : L(
                "scroll_grid.fill_screen.single_column",
                "With the focus anchor on %1$@, only a single column "
                    + "fills the screen.",
                anchor
            )
    }
}
