import Foundation

/// `scroll.*` — scrolling layout command records (#1033). The
/// largest exemplar group: one of every argument shape the
/// surface has.
extension APIReference {
    static let scrollRecords: [String: APIRecord] = [
        "set_slot_size": APIRecord(
            "Sets the column or row size in points; a \"NN%\" "
                + "string is a fraction, 0 is auto.",
            .number("size")
        ),
        "set_anchor": APIRecord(
            "Sets where the focused window comes to rest in the "
                + "viewport.",
            .choice("anchor", ScrollingParams.Anchor.self)
        ),
        "set_orientation": APIRecord(
            "Sets whether columns scroll left/right or rows "
                + "scroll up/down.",
            .choice(
                "orientation",
                ScrollingParams.Orientation.self
            )
        ),
        "set_shared_tracks": APIRecord(
            "Sets whether windows can share a column or row; off "
                + "gives each its own.",
            .boolean("enabled")
        ),
        "set_new_window": APIRecord(
            "Sets whether a new window gets a column or row of its "
                + "own or joins the focused one.",
            .choice("rule", ScrollingParams.NewWindow.self)
        ),
        "set_new_window_placement": APIRecord(
            "Sets where a new window lands in the row, or in the "
                + "focused column where it joins that.",
            .choice("placement", SpawnPlacement.self)
        ),
        "set_fill_when_alone": APIRecord(
            "A single column or row takes the whole screen, and "
                + "with the follow anchor several with room to "
                + "spare stretch; off keeps the slot size.",
            .boolean("enabled")
        ),
        "set_slot_size_override": APIRecord(
            "Overrides the slot size for one Space; same value "
                + "shape as the global setter.",
            .space("space"),
            .number("size")
        ),
        "set_anchor_override": APIRecord(
            "Overrides the anchor for one Space.",
            .space("space"),
            .choice("anchor", ScrollingParams.Anchor.self)
        ),
        "set_orientation_override": APIRecord(
            "Overrides the orientation for one Space.",
            .space("space"),
            .choice(
                "orientation",
                ScrollingParams.Orientation.self
            )
        ),
        "set_shared_tracks_override": APIRecord(
            "Overrides sharing a column or row for one Space.",
            .space("space"),
            .boolean("enabled")
        ),
        "set_new_window_override": APIRecord(
            "Overrides where a new window goes for one Space.",
            .space("space"),
            .choice("rule", ScrollingParams.NewWindow.self)
        ),
        "set_app_bar_visibility": APIRecord(
            "Sets the scrolling App Bar to always, auto or "
                + "hidden, or on one screen or area.",
            .choice("visibility", ShelfVisibility.self),
            .text("screen", optional: true)
        ),
        "set_app_bar_active_indicator": APIRecord(
            "Overrides the App Bar's focus marker for this "
                + "layout.",
            .choice(
                "indicator",
                AppBarStyle.ActiveIndicator.self
            )
        ),
        "set_app_bar_title_cap": APIRecord(
            "Overrides the App Bar's title length cap for this "
                + "layout.",
            .integer("characters")
        ),
        "set_app_bar_group_adjacent_windows": APIRecord(
            "Overrides same-app window grouping in the App Bar "
                + "for this layout.",
            .boolean("enabled")
        ),
    ]
}
