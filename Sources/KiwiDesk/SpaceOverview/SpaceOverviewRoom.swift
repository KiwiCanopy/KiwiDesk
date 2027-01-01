import CoreGraphics

/// What the eye sees of a panel in the Space overview (#4528), so its
/// icon and title never stand half under another window.
struct SpaceOverviewRoom: Equatable {
    /// The panel at its place.
    let size: CGSize
    /// What its Space and the screen show of it, from its top left.
    let seen: CGRect
    /// What stands before that part, as far out as it reaches.
    let covers: [CGRect]
    /// The largest part in sight, for when the whole has no place.
    let free: CGRect

    init(size: CGSize) {
        self.init(
            whole: CGRect(origin: .zero, size: size),
            within: CGRect(origin: .zero, size: size),
            covers: []
        )
    }

    /// `whole` cut to `within`, then beside each of `covers` in turn
    /// the largest strip it leaves.
    init(whole: CGRect, within: CGRect, covers: [CGRect]) {
        size = whole.size
        let left = min(max(whole.minX, within.minX), whole.maxX)
        let top = min(max(whole.minY, within.minY), whole.maxY)
        let seen = CGRect(
            x: left,
            y: top,
            width: max(min(whole.maxX, within.maxX) - left, 0),
            height: max(min(whole.maxY, within.maxY) - top, 0)
        )
        var free = seen
        for cover in covers { free = Self.largest(of: free, beside: cover) }
        func own(_ rect: CGRect) -> CGRect {
            rect.offsetBy(dx: -whole.minX, dy: -whole.minY)
        }
        self.seen = Self.whole(own(seen))
        self.free = Self.whole(own(free))
        self.covers = covers.filter {
            let cut = seen.intersection($0)
            return !cut.isNull && cut.width > 0 && cut.height > 0
        }
        .map { Self.around(own($0)) }
    }

    /// Where a block of `size` stands, `margin` clear of all: in the
    /// panel's middle, else the shortest way from it, off one axis
    /// before both. Nil where it fits nowhere.
    func origin(of block: CGSize, margin: CGFloat) -> CGPoint? {
        let most = CGPoint(
            x: seen.maxX - margin - block.width,
            y: seen.maxY - margin - block.height
        )
        let least = CGPoint(x: seen.minX + margin, y: seen.minY + margin)
        guard least.x <= most.x, least.y <= most.y else { return nil }
        let middle = CGPoint(
            x: ((size.width - block.width) / 2).rounded(),
            y: ((size.height - block.height) / 2).rounded()
        )
        let held = covers.map { $0.insetBy(dx: -margin, dy: -margin) }
        // The nearest free place touches an edge where it is off.
        let across =
            [middle.x, least.x, most.x]
            + held.flatMap { [$0.minX - block.width, $0.maxX] }
        let down =
            [middle.y, least.y, most.y]
            + held.flatMap { [$0.minY - block.height, $0.maxY] }
        func isFree(_ x: CGFloat, _ y: CGFloat) -> Bool {
            x >= least.x && x <= most.x && y >= least.y && y <= most.y
                && !held.contains {
                    x < $0.maxX && x + block.width > $0.minX
                        && y < $0.maxY && y + block.height > $0.minY
                }
        }
        // Up, then left, where two are as near.
        func cost(_ at: CGPoint) -> [CGFloat] {
            let by = CGPoint(x: at.x - middle.x, y: at.y - middle.y)
            return [
                by.x != 0 && by.y != 0 ? 1 : 0,
                by.x * by.x + by.y * by.y, at.y, at.x,
            ]
        }
        return across.flatMap { x in
            down.filter { isFree(x, $0) }.map { CGPoint(x: x, y: $0) }
        }
        .min { cost($0).lexicographicallyPrecedes(cost($1)) }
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

    /// In whole points, outward, by the same slack.
    private static func around(_ rect: CGRect) -> CGRect {
        let slack = 0.01
        let left = (rect.minX + slack).rounded(.down)
        let top = (rect.minY + slack).rounded(.down)
        return CGRect(
            x: left,
            y: top,
            width: (rect.maxX - slack).rounded(.up) - left,
            height: (rect.maxY - slack).rounded(.up) - top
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
