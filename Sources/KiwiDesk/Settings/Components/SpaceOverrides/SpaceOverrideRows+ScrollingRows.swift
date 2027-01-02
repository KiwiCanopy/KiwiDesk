import KiwiDeskCore
import SwiftUI

/// Scrolling's per-space override rows.
extension SpaceOverrideRows {
    @ViewBuilder
    var scrollingRows: some View {
        OverridePickerRow(
            label: L("scroll_grid.orientation", "Orientation"),
            value: binding(
                \.scrolling.override,
                space,
                \.orientation
            ),
            global: g.scrolling.orientation,
            options: [
                (.horizontal, L("scroll_grid.horizontal", "Horizontal")),
                (.vertical, L("scroll_grid.vertical", "Vertical")),
            ]
        )
        OverridePickerRow(
            label: L("scroll_grid.focus_anchor", "Focus anchor"),
            value: binding(\.scrolling.override, space, \.anchor),
            global: g.scrolling.anchor,
            options: anchorOptions
        )
        OverrideSlotSizeRow(
            model: model,
            isVertical: scrollingIsVertical,
            space: space,
            value: binding(\.scrolling.override, space, \.slotSize),
            // The inherited value is the global slot size (the
            // per-space override is the only layer above it), so
            // unchecked shows it and checking seeds it — no jump.
            global: g.scrolling.slotSize
        )
        OverrideToggleRow(
            label: LayoutHelp.sharedTracksLabel,
            value: binding(\.scrolling.override, space, \.sharedTracks),
            global: g.scrolling.sharedTracks,
            help: LayoutHelp.sharedTracks
        )
        OverridePickerRow(
            label: L("scroll_grid.new_window", "New window"),
            value: binding(\.scrolling.override, space, \.newWindow),
            global: g.scrolling.newWindow,
            options: ScrollingParams.NewWindow.allCases.map {
                (
                    $0,
                    ScrollNewWindowLabel.text(
                        for: $0,
                        isVertical: scrollingIsVertical
                    )
                )
            }
        )
        .modifier(
            GreyOut(
                active: gates.inertReason(
                    for: .layout(.scrollingOverrideNewWindow)
                ) != nil,
                help: gates.inertReason(
                    for: .layout(.scrollingOverrideNewWindow)
                ).map(SpacesGateHelp.sentence) ?? ""
            )
        )
    }

    /// Every anchor the enum declares, labelled by
    /// `ScrollAnchorLabel` — the same source the Layout Defaults
    /// card's segmented picker reads, so the two offer the same
    /// set without either hand-listing it.
    private var anchorOptions: [(ScrollingParams.Anchor, String)] {
        ScrollingParams.Anchor.allCases.map {
            (
                $0,
                ScrollAnchorLabel.text(
                    for: $0,
                    isVertical: scrollingIsVertical
                )
            )
        }
    }

    /// Effective scroll orientation for space (#239).
    private var scrollingIsVertical: Bool {
        g.resolvedScrolling(for: space).orientation == .vertical
    }
}
