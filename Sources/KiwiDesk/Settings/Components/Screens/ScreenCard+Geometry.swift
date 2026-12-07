import CoreGraphics
import Foundation
import KiwiDeskCore

extension ScreenCard {
    /// The height of the band a split card names its screen in
    /// (#3697 ▸ owner, ui-designer 2026-11-27); none on a whole card,
    /// whose one pane carries the header.
    nonisolated static func band(_ split: ScreenSplit?) -> CGFloat {
        split == nil ? 0 : ScreenCardChips.bandHeight
    }

    /// Where the panes, dividers and capsules lay out on a card of
    /// `size`: all of it under the band and, on the main card, the
    /// Follows main strip's `strip` room (#3805).
    nonisolated static func areaRect(
        of size: CGSize,
        split: ScreenSplit?,
        strip: CGFloat = 0
    ) -> CGRect {
        let band = band(split) + strip
        return CGRect(
            x: 0,
            y: band,
            width: size.width,
            height: max(0, size.height - band)
        )
    }

    /// Each pane's rect on a card of `size`, below its band.
    nonisolated static func paneRects(
        of split: ScreenSplit?,
        in size: CGSize,
        strip: CGFloat = 0
    ) -> [(id: Int, rect: CGRect)] {
        let area = areaRect(of: size, split: split, strip: strip)
        return ScreenArrangement.unitAreas(of: split).map { unit in
            (
                unit.id,
                ScreenArrangement.paneRect(unit.rect, in: area.size)
                    .offsetBy(dx: 0, dy: area.minY)
            )
        }
    }
}
