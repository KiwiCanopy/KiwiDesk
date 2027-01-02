import KiwiDeskCore
import SwiftUI

/// Scrolling's column rows and its fill switch (#4619).
extension LayoutCard {
    var scrollSharedTracksRow: some View {
        ToggleRow(
            label: LayoutHelp.sharedTracksLabel,
            isOn: scrolling.sharedTracks,
            help: LayoutHelp.sharedTracks
        )
    }

    var scrollNewWindowRow: ChoiceStripRow<ScrollingParams.NewWindow> {
        ChoiceStripRow(
            label: L("scroll_grid.new_window", "New window"),
            selection: scrolling.newWindow,
            options: ScrollingParams.NewWindow.allCases.map {
                (
                    ScrollNewWindowLabel.text(
                        for: $0,
                        isVertical: isVertical
                    ),
                    $0
                )
            },
            stacks: true
        )
    }

    var scrollPositionRow: some View {
        PlacementPicker(
            placement: scrolling.newWindowPlacement,
            label: L("scroll_grid.position", "Position"),
            help: LayoutHelp.scrollPosition
        )
    }

    /// The fill switch (#1389, #4619), with what a fixed anchor leaves
    /// of it under the row while it is on.
    var scrollFillWhenAloneRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            ToggleRow(
                label: LayoutHelp.fillScreenLabel,
                isOn: scrolling.fillWhenAlone,
                help: LayoutHelp.fillScreen
            )
            if let line = LayoutHelp.fillScreenLimit(
                model.config.settings.scrolling
            ) {
                Text(line)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, ToggleRow.captionIndent)
            }
        }
    }
}
