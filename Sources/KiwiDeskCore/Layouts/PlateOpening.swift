import CoreGraphics

/// Where a plated window opens while it has focus (#3808): at its
/// own size, holding its cell, inside the usable frame, covering
/// the least live-window area — a neighbour's gap costing as
/// much as the neighbour, so sparing one by eating a gap buys
/// nothing —
/// then the fewest plates, then flush with the most usable edges,
/// then nearest its cell. It grows toward screen edges and other
/// plates first. Pure; frames are AX coordinates.
public enum PlateOpening {
    /// Points within which two plate edges are one edge.
    static let tolerance: CGFloat = 1

    /// Where a window stood open, and the cell it opened from.
    public struct Kept: Equatable, Sendable {
        public var window: WindowID
        public var cell: CGRect
        public var frame: CGRect

        public init(window: WindowID, cell: CGRect, frame: CGRect) {
            self.window = window
            self.cell = cell
            self.frame = frame
        }

        /// Whether the open frame still answers: the same cell,
        /// and the window still opens at the same size.
        public func holds(_ cell: CGRect, _ size: CGSize) -> Bool {
            let t = PlateOpening.tolerance
            func near(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) <= t }
            return near(self.cell.minX, cell.minX)
                && near(self.cell.minY, cell.minY)
                && near(self.cell.width, cell.width)
                && near(self.cell.height, cell.height)
                && near(frame.width, size.width)
                && near(frame.height, size.height)
        }
    }

    public static func frame(
        cell: CGRect,
        size: CGSize,
        usable: CGRect,
        live: [CGRect],
        plates: [CGRect],
        gap: CGSize = .zero
    ) -> CGRect {
        let live = live.map { $0.insetBy(dx: -gap.width, dy: -gap.height) }
        let xs = positions(
            cellMin: cell.minX,
            cellMax: cell.maxX,
            length: size.width,
            usableMin: usable.minX,
            usableMax: usable.maxX,
            edges: (live + plates).flatMap { [$0.minX, $0.maxX] }
        )
        let ys = positions(
            cellMin: cell.minY,
            cellMax: cell.maxY,
            length: size.height,
            usableMin: usable.minY,
            usableMax: usable.maxY,
            edges: (live + plates).flatMap { [$0.minY, $0.maxY] }
        )
        var best: (rect: CGRect, score: Score)?
        for x in xs {
            for y in ys {
                let rect = CGRect(origin: CGPoint(x: x, y: y), size: size)
                let score = Score(
                    covered: live.reduce(0) { $0 + overlap(rect, $1) },
                    plates: plates.filter { overlap(rect, $0) > 0 }.count,
                    loose: looseEdges(rect, usable),
                    distance: hypot(
                        rect.midX - cell.midX,
                        rect.midY - cell.midY
                    )
                )
                if best.map({ score < $0.score }) ?? true {
                    best = (rect, score)
                }
            }
        }
        return best?.rect ?? CGRect(origin: cell.origin, size: size)
    }

    /// The origins along one axis worth scoring: the range that
    /// keeps the cell inside and the window on the usable frame,
    /// its two ends and every neighbour edge it can line up with.
    /// A window longer than the usable frame starts at its edge.
    static func positions(
        cellMin: CGFloat,
        cellMax: CGFloat,
        length: CGFloat,
        usableMin: CGFloat,
        usableMax: CGFloat,
        edges: [CGFloat]
    ) -> [CGFloat] {
        let low = max(cellMax - length, usableMin)
        let high = min(cellMin, usableMax - length)
        guard low <= high else {
            return [length > usableMax - usableMin ? usableMin : low]
        }
        var found: Set<CGFloat> = [low, high]
        for edge in edges {
            for candidate in [edge, edge - length]
            where candidate >= low && candidate <= high {
                found.insert(candidate)
            }
        }
        return found.sorted()
    }

    /// How many of `rect`'s four sides miss the usable frame's.
    private static func looseEdges(_ rect: CGRect, _ usable: CGRect) -> Int {
        let t = tolerance
        let flush = [
            abs(rect.minX - usable.minX) <= t,
            abs(rect.maxX - usable.maxX) <= t,
            abs(rect.minY - usable.minY) <= t,
            abs(rect.maxY - usable.maxY) <= t,
        ]
        return flush.filter { !$0 }.count
    }

    private static func overlap(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let shared = a.intersection(b)
        return shared.isNull ? 0 : shared.width * shared.height
    }

    struct Score {
        var covered: CGFloat
        var plates: Int
        var loose: Int
        var distance: CGFloat

        /// Coverage rounds to whole square points: two shifts
        /// across one span trade equal area, up to rounding.
        static func < (a: Score, b: Score) -> Bool {
            (a.covered.rounded(), a.plates, a.loose, a.distance)
                < (b.covered.rounded(), b.plates, b.loose, b.distance)
        }
    }
}
