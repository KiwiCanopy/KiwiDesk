import KiwiDeskCore
import SwiftUI

/// The preview of a short row that stretches to fill the screen
/// (#4619): one column under any anchor, several under one that
/// keeps the row on screen.
extension ScrollingSchematic {
    private func asked(screenLen: CGFloat) -> CGFloat {
        max(14, slot(screenLen: screenLen))
    }

    /// The slot as drawn: Core's stretched one where the row is short.
    func drawnSlot(screenLen: CGFloat) -> CGFloat {
        let asked = asked(screenLen: screenLen)
        guard fillWhenAlone, !lone,
            anchor.keepsRowOnScreen || row.slots.count == 1
        else { return asked }
        return ScrollingLayout.filled(
            size: asked,
            count: row.slots.count,
            along: screenLen,
            gap: Self.slotGap
        )
    }

    /// Whether the frame drawn at `along` shows a stretched row.
    func fillsRow(along: CGFloat) -> Bool {
        let screenLen = along * screenFraction
        return drawnSlot(screenLen: screenLen)
            > asked(screenLen: screenLen)
    }

    var filledCaption: String {
        orientation == .vertical
            ? L(
                "layout.schematic.scrolling.caption_filled_rows",
                "While the rows leave room, they stretch to fill "
                    + "the screen. %1$@",
                insertionClause
            )
            : L(
                "layout.schematic.scrolling.caption_filled_columns",
                "While the columns leave room, they stretch to fill "
                    + "the screen. %1$@",
                insertionClause
            )
    }

    var filledAxLabel: String {
        orientation == .vertical
            ? L(
                "layout.schematic.scrolling.ax_filled_rows",
                "Scrolling preview: a few rows stretched to fill the "
                    + "whole screen."
            )
            : L(
                "layout.schematic.scrolling.ax_filled_columns",
                "Scrolling preview: a few columns stretched to fill "
                    + "the whole screen."
            )
    }
}
