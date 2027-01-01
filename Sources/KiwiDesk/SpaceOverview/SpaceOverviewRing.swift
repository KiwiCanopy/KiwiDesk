import CoreGraphics

/// Whether a window's ring may go behind the windows over it, or would
/// be lost there (#4528).
enum SpaceOverviewRing {
    /// Under a fifth the ring stays in front. A window that peeks out
    /// by one long side keeps more than that.
    static let leastShare: CGFloat = 0.2

    /// A neighbour that only touches `window` does not cover it.
    static func covers(_ other: CGRect, _ window: CGRect) -> Bool {
        let shared = other.intersection(window)
        return !shared.isNull && shared.width > 1 && shared.height > 1
    }

    /// How much of the way round a window stays in sight on `screen`, 0
    /// to 1. By the window's own edge: its ring stands out past a cover
    /// of the same size.
    static func share(
        of ring: CGRect,
        leftBy covers: [CGRect],
        in screen: CGRect
    ) -> CGFloat {
        let length = 2 * (ring.width + ring.height)
        guard length > 0 else { return 0 }
        // Two edges at one place on the desk differ in the last bits
        // once they are scaled.
        let near = covers.map { $0.insetBy(dx: -1, dy: -1) }
        let sight = screen.insetBy(dx: -1, dy: -1)
        let rows = [ring.minY, ring.maxY]
            .filter { sight.minY <= $0 && $0 <= sight.maxY }
            .map { y in
                open(
                    max(ring.minX, screen.minX),
                    min(ring.maxX, screen.maxX),
                    near.filter { $0.minY <= y && y <= $0.maxY }
                        .map { ($0.minX, $0.maxX) }
                )
            }
        let columns = [ring.minX, ring.maxX]
            .filter { sight.minX <= $0 && $0 <= sight.maxX }
            .map { x in
                open(
                    max(ring.minY, screen.minY),
                    min(ring.maxY, screen.maxY),
                    near.filter { $0.minX <= x && x <= $0.maxX }
                        .map { ($0.minY, $0.maxY) }
                )
            }
        return (rows + columns).reduce(0, +) / length
    }

    /// What `spans` leave of the side from `start` to `end`.
    private static func open(
        _ start: CGFloat,
        _ end: CGFloat,
        _ spans: [(from: CGFloat, to: CGFloat)]
    ) -> CGFloat {
        var left: CGFloat = 0
        var at = start
        for span in spans.sorted(by: { $0.from < $1.from }) {
            left += max(0, min(span.from, end) - at)
            at = max(at, span.to)
        }
        return left + max(0, end - at)
    }
}
