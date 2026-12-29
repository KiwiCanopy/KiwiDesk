import CoreGraphics
import KiwiDeskCore

/// The Desktops side's sizes, derived from the desk and the panel
/// (#3164, #3570 ruling 4): each screen is a column in physical
/// order, its Spaces stacked downward. One line height for every
/// column, the largest from 36 down to 30 pt at which the tallest
/// column stands whole under the cap; the columns share the panel's
/// width, never narrower than 224 pt, past which the row of screens
/// scrolls sideways; a line's icon slots follow its column's width.
/// A split screen counts an area header and its gap per area
/// (#3572). Pure, so the side and the state read one answer.
struct DesktopsGeometry: Equatable {
    static let tallestLine: CGFloat = 36
    static let shortestLine: CGFloat = 30
    static let narrowestColumn: CGFloat = 224
    /// A screen column's header line.
    static let headerHeight: CGFloat = 22
    /// An area group's header on a split screen (#3572 ruling 2).
    static let areaHeight: CGFloat = 16
    /// The strip of lineups above the screens, its divider included
    /// (#4229).
    static let stripHeight: CGFloat = 36
    /// The side's own padding above and below its columns.
    static let sidePadding: CGFloat = 8
    /// Between a column's header and its first line, and between an
    /// area header and its lines.
    static let headerGap: CGFloat = 4
    static let areaGap: CGFloat = 2
    /// A column's inner margin on each side, and the divider
    /// between two columns.
    static let columnInset: CGFloat = 6
    static let divider = KiwiHubPaint.hairline
    /// The columns' margin inside the panel on each side: the
    /// selection inset plus the header's own indent.
    static let rowInset: CGFloat = KeyPanelStyle.selectionInset + 10
    /// A line's horizontal padding, its Space name's least width
    /// and the two "+n" counts, which icon slots never take; the
    /// line's own spacing between those comes out of the name's.
    static let linePadding: CGFloat = 4
    static let labelReserve: CGFloat = 64
    /// Added to the name's reserve for each part a row shows after
    /// the first, so a two-digit ID stays whole (#4460).
    static let partReserve: CGFloat = SpaceIconTile.side + 4
    static let moreReserve: CGFloat = 32
    static let iconGap: CGFloat = 2

    /// Every Space line's height.
    let line: CGFloat
    /// Each screen column's width, in overview order.
    let columns: [CGFloat]
    /// The height each screen column's lines take below its
    /// header, whole.
    let stacks: [CGFloat]
    /// The strip's height, 0 where there is no lineup.
    let strip: CGFloat
    /// The side's height: the tallest column whole up to the cap,
    /// past which the columns scroll down.
    let height: CGFloat
    /// The width a line keeps for its label (`labelReserve`).
    let label: CGFloat
    /// The width the side asks of the panel (`preferredWidth`).
    let preferred: CGFloat

    init(overview: DesktopOverview, width: CGFloat, cap: CGFloat) {
        let screens = overview.screens
        let strip = overview.lineups.isEmpty ? 0 : Self.stripHeight
        self.strip = strip
        let budget = cap - strip - Self.chrome
        let line = Self.lineHeight(screens, budget: budget)
        self.line = line
        stacks = screens.map { Self.stack($0, line: line) }
        columns = Self.columns(
            count: screens.count,
            room: width - 2 * Self.rowInset
        )
        height = min(strip + Self.chrome + (stacks.max() ?? 0), cap)
        label =
            Self.labelReserve
            + CGFloat(max(overview.spaceParts.count - 1, 0))
            * Self.partReserve
        preferred = Self.preferredWidth(of: overview)
    }

    /// The width the side asks of the panel (#3570 ruling 4): one
    /// narrowest column per screen, its dividers and its margins.
    /// The panel grants it up to its limit, past which the row of
    /// screens scrolls sideways.
    static func preferredWidth(of overview: DesktopOverview) -> CGFloat {
        let n = CGFloat(max(overview.screens.count, 1))
        return 2 * rowInset + n * narrowestColumn + (n - 1) * divider
    }

    /// A Space line's icon: the line height less 8, so never under
    /// the Windows rows' 22 pt at the shortest line.
    var icon: CGFloat { line - 8 }

    /// The height of the scroll below the screens' headers.
    var body: CGFloat {
        max(columnsHeight - Self.chrome, 0)
    }

    /// The height of the screens' columns below the strip.
    var columnsHeight: CGFloat { height - strip }

    /// The icon slots each screen column's lines show at once; more
    /// fold into "+n".
    var slots: [Int] {
        columns.map { column in
            let room =
                column - 2 * Self.columnInset - 2 * Self.linePadding
                - label - Self.moreReserve
            let slot = icon + Self.iconGap
            return max(Int(((room + Self.iconGap) / slot).rounded(.down)), 1)
        }
    }

    /// The columns of `count` screens sharing `room`.
    static func columns(count: Int, room: CGFloat) -> [CGFloat] {
        guard count > 0 else { return [] }
        let n = CGFloat(count)
        let share = ((room - (n - 1) * divider) / n).rounded(.down)
        return Array(repeating: max(share, narrowestColumn), count: count)
    }

    /// What the side stands besides its columns' lines: its
    /// padding and a column's header.
    static var chrome: CGFloat {
        2 * sidePadding + headerHeight + headerGap
    }

    /// The largest line height at which the tallest column fits
    /// `budget`, held between the shortest and the tallest line.
    private static func lineHeight(
        _ screens: [DesktopOverview.Screen],
        budget: CGFloat
    ) -> CGFloat {
        let fits = screens.map { screen -> CGFloat in
            let lines = screen.spaces.count
            guard lines > 0 else { return tallestLine }
            let fixed = stack(screen, line: 0)
            return ((budget - fixed) / CGFloat(lines)).rounded(.down)
        }
        let fit = fits.min() ?? tallestLine
        return min(max(fit, shortestLine), tallestLine)
    }

    /// One screen's lines stacked at `line` each, with, on a split
    /// screen, each area's header and its gap.
    static func stack(
        _ screen: DesktopOverview.Screen,
        line: CGFloat
    ) -> CGFloat {
        CGFloat(screen.areas.count) * (areaHeight + areaGap)
            + CGFloat(screen.spaces.count) * line
    }
}
