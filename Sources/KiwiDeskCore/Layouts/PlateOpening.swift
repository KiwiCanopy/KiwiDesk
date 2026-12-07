import CoreGraphics

/// Where a plated window opens while it has focus (#3808): at its
/// own size, holding its cell, inside the usable frame, covering
/// the least live-window area, then the fewest plates, then
/// staying nearest its cell — so it grows toward screen edges and
/// other plates first. Pure; frames are AX coordinates.
public enum PlateOpening {
    public static func frame(
        cell: CGRect,
        size: CGSize,
        usable: CGRect,
        live: [CGRect],
        plates: [CGRect]
    ) -> CGRect {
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

    private static func overlap(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let shared = a.intersection(b)
        return shared.isNull ? 0 : shared.width * shared.height
    }

    struct Score: Comparable {
        var covered: CGFloat
        var plates: Int
        var distance: CGFloat

        static func < (a: Score, b: Score) -> Bool {
            (a.covered, a.plates, a.distance)
                < (b.covered, b.plates, b.distance)
        }
    }
}
