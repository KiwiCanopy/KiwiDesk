import CoreGraphics

/// What the eye sees of a panel in the Space overview (#4528), so its
/// icon and title never stand half under another window.
struct SpaceOverviewRoom: Equatable {
    /// The panel at its place.
    let size: CGSize
    /// The part to write in, from the panel's top left.
    let free: CGRect

    init(size: CGSize) {
        self.size = size
        free = Self.whole(CGRect(origin: .zero, size: size))
    }

    /// `whole` cut to `within`, then beside each of `covers` in turn
    /// the largest strip it leaves.
    init(whole: CGRect, within: CGRect, covers: [CGRect]) {
        size = whole.size
        let left = min(max(whole.minX, within.minX), whole.maxX)
        let top = min(max(whole.minY, within.minY), whole.maxY)
        var free = CGRect(
            x: left,
            y: top,
            width: max(min(whole.maxX, within.maxX) - left, 0),
            height: max(min(whole.maxY, within.maxY) - top, 0)
        )
        for cover in covers { free = Self.largest(of: free, beside: cover) }
        self.free = Self.whole(
            free.offsetBy(dx: -whole.minX, dy: -whole.minY)
        )
    }

    /// In whole points, or a fraction more draws the title anew. The
    /// slack keeps an edge on a whole point there after the rounding
    /// of a slid row.
    private static func whole(_ rect: CGRect) -> CGRect {
        let slack = 0.01
        let left = (rect.minX - slack).rounded(.up)
        let top = (rect.minY - slack).rounded(.up)
        return CGRect(
            x: left,
            y: top,
            width: max((rect.maxX + slack).rounded(.down) - left, 0),
            height: max((rect.maxY + slack).rounded(.down) - top, 0)
        )
    }

    private static func largest(
        of rect: CGRect,
        beside cover: CGRect
    ) -> CGRect {
        let cut = rect.intersection(cover)
        guard !cut.isNull, cut.width > 0, cut.height > 0 else { return rect }
        let strips = [
            CGRect(
                x: rect.minX,
                y: rect.minY,
                width: cut.minX - rect.minX,
                height: rect.height
            ),
            CGRect(
                x: cut.maxX,
                y: rect.minY,
                width: rect.maxX - cut.maxX,
                height: rect.height
            ),
            CGRect(
                x: rect.minX,
                y: rect.minY,
                width: rect.width,
                height: cut.minY - rect.minY
            ),
            CGRect(
                x: rect.minX,
                y: cut.maxY,
                width: rect.width,
                height: rect.maxY - cut.maxY
            ),
        ]
        return strips.max {
            $0.width * $0.height < $1.width * $1.height
        } ?? rect
    }
}
