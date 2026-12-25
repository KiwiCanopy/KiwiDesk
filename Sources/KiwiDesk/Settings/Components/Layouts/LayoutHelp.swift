import KiwiDeskCore

/// Shared localized help text for layout settings across panels (#94).
enum LayoutHelp {
    @MainActor static var splitStrategy: String {
        L(
            "layout_params.split_strategy.help",
            "**%1$@** — Cuts whichever side of the "
                + "region is longer, keeping new windows close "
                + "to square.\n**%2$@** — Alternates "
                + "left/right and top/bottom cuts as the layout "
                + "gets deeper, regardless of shape.",
            L("layout_params.longest_side", "Longest side"),
            L("layout_params.alternating", "Alternating")
        )
    }

    @MainActor static var splitRatioH: String {
        L(
            "layout_params.split_ratio_h.help",
            "How much of a side-by-side split's width goes to "
                + "the earlier window; the later window gets "
                + "the rest. Applies to every left/right split."
        )
    }

    @MainActor static var splitRatioV: String {
        L(
            "layout_params.split_ratio_v.help",
            "How much of a stacked split's height goes to the "
                + "earlier window; the later window gets the "
                + "rest. Applies to every top/bottom split."
        )
    }

    /// Stack zone position help text (#222).
    @MainActor static var stackPosition: String {
        L(
            "layout_params.stack_position.help",
            "Which side of the screen the stack zone takes; "
                + "the master zone gets the other side. The "
                + "stack lines up to fit its strip: a left or "
                + "right stack runs top to bottom, a top or "
                + "bottom stack side by side."
        )
    }

    /// Master zone orientation help text (#222).
    @MainActor static var masterOrientation: String {
        L(
            "layout_params.master_orientation.help",
            "How the master zone lines up its windows when "
                + "the master count is more than one: stacked "
                + "top to bottom, or side by side."
        )
    }

    /// "If one window, fill the screen" (#1389), one label and one
    /// help for the scrolling and stack rows: the sentence names
    /// no slot or zone, so it holds for both.
    @MainActor static var fillWhenAloneLabel: String {
        L(
            "layout_params.fill_when_alone",
            "If one window, fill the screen"
        )
    }

    @MainActor static var fillWhenAlone: String {
        L(
            "layout_params.fill_when_alone.help",
            "When on, a lone window takes the whole screen and "
                + "starts sharing when a second one opens. When "
                + "off, it keeps the size it would have beside "
                + "a neighbour, and the rest of the screen stays "
                + "empty."
        )
    }

    /// Monocle hide style help text (#881, #818).
    @MainActor static var monocleHideStyle: String {
        L(
            "monocle.hide_style.help",
            "Other windows showing through the focused one, "
                + "or around it? Choose **%2$@**: hidden windows "
                + "park in a corner instead, and focus changes "
                + "instantly. A thin edge of each parked window "
                + "stays visible there.\n**%1$@** — Hidden "
                + "windows stay behind the focused one, at full "
                + "size.",
            L("monocle.hide_style.stack", "Stack behind"),
            L("monocle.hide_style.park", "Park in corner")
        )
    }

    /// Monocle's "Maximize windows" label (#2976).
    @MainActor static var monocleMaximizeWindowsLabel: String {
        L("monocle.maximize_windows", "Maximize windows")
    }

    /// Monocle's "Maximize windows" help text, as ruled (#2976):
    /// the bars read as for a maximized window (#3346).
    @MainActor static var monocleMaximizeWindows: String {
        L(
            "monocle.maximize_windows.help",
            "Every window fills the screen with no gaps, and the "
                + "focus border and marks step aside. The bars do "
                + "not cover the windows; they come in as they do "
                + "over any maximized window."
        )
    }

    /// The line under Monocle's "Maximize windows" naming the row
    /// that sets how its bars come in (#3346), its link at the slot.
    @MainActor static var monocleMaximizeBarsProse: String {
        L(
            "monocle.maximize_windows.bars_link",
            "How the bars come in is set in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    /// Scrolling slot size override help text (#290, #818).
    @MainActor static var slotSize: String {
        L(
            "space_override.slot_size.help",
            "Sets each scrolling window's size along the scroll "
                + "direction — the column width when the "
                + "orientation is %1$@, the row height when it "
                + "is %2$@. As a unit, %3$@ is a share of one "
                + "window plus one gap, so 50%% is exactly two "
                + "windows, gaps included (95%% out of the box); "
                + "%4$@ fixes an exact size.",
            L("scroll_grid.horizontal", "Horizontal"),
            L("scroll_grid.vertical", "Vertical"),
            L("slot_size.percent", "Percent"),
            L("slot_size.points", "Points")
        )
    }

    /// Scrolling focus shift animation help text (#290).
    @MainActor static var animateFocusShifts: String {
        L(
            "scroll_grid.animate_focus_shifts.help",
            "Moves windows smoothly when focus changes in a "
                + "Scrolling Space. Turn this off to move the "
                + "layout immediately."
        )
    }

    /// The Auto-size grid caption, its link at
    /// `CrossReferenceRow.linkSlot` (#4152 ▸ lane 7).
    @MainActor static var gridAutoSizeProse: String {
        L(
            "scroll_grid.auto_size_caption_linked",
            "Fits as many columns and rows as the screen allows, "
                + "down to the size set in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    /// The Auto track limit caption, its link at the same slot.
    @MainActor static var trackAutoLimitProse: String {
        L(
            "track.auto_tracks_caption_linked",
            "Fits as many tracks as the screen allows, down to the "
                + "size set in %1$@. Tracks open and collapse as "
                + "windows come and go.",
            CrossReferenceRow.linkSlot
        )
    }

    /// Default new window placement help text (`PlacementPicker`,
    /// §5 type-checker budget).
    @MainActor static var newWindowPlacement: String {
        L(
            "placement.new_window.help",
            "Where a new window lands relative to the others: "
                + "First or Last in the layout's order, or "
                + "right before or after whichever window is "
                + "focused at the moment it opens."
        )
    }

    /// Track new window placement help text (#818).
    @MainActor static var trackPosition: String {
        L(
            "track.new_window_position.help",
            "With \u{201C}%1$@\u{201D}, where the new track "
                + "lands among the tracks; with "
                + "\u{201C}%2$@\u{201D}, where the window lands "
                + "inside that track: %3$@, %4$@, or right "
                + "before or after the focused window.",
            L("track.new_window.own", "Opens its own track"),
            L(
                "track.new_window.focused",
                "Fills the focused track"
            ),
            L("placement.first", "First"),
            L("placement.last", "Last")
        )
    }
}
