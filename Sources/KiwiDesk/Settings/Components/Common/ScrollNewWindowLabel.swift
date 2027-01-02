import KiwiDeskCore

/// The names of Scrolling's two "New window" choices (#4619), one copy
/// for the card, a Space's own rows and the change list.
@MainActor
enum ScrollNewWindowLabel {
    static func text(
        for choice: ScrollingParams.NewWindow,
        isVertical: Bool
    ) -> String {
        switch (choice, isVertical) {
        case (.ownTrack, false):
            return L("scroll_grid.new_window.own", "In its own column")
        case (.ownTrack, true):
            return L("scroll_grid.new_window.own_row", "In its own row")
        case (.focusedTrack, false):
            return L(
                "scroll_grid.new_window.focused",
                "In the focused column"
            )
        case (.focusedTrack, true):
            return L(
                "scroll_grid.new_window.focused_row",
                "In the focused row"
            )
        }
    }
}
