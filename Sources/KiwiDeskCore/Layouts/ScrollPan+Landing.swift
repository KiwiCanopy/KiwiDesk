import CoreGraphics

/// Where a row lands when the fingers lift (#4515).
extension ScrollPan {
    /// Lift speed that reads as a flick, in points per second.
    static let flick: CGFloat = 700
    /// The fastest speed a landing slide starts at.
    static let launchLimit: CGFloat = 4000

    struct Landing: Equatable {
        /// The window's place in the row.
        var index: Int
        /// The way the fingers pushed off the row's end from its
        /// last window there: 1 past the last, -1 past the first.
        var offEnd: Int?
        /// The lift was a flick: only one goes round the end.
        var flicked = false
    }

    /// The window the lift focuses: the one whose own rest is
    /// nearest, the start's on a tie, so an unmoved row stays; travel
    /// against a `follow` row's end counts on from there. A flick goes
    /// at least one past the start, save one that turns back towards
    /// it. A window `skip` leaves out is passed over.
    func landing(
        speed: CGFloat,
        skipping skip: @escaping (WindowID) -> Bool = { _ in false }
    ) -> Landing {
        let skip = columnSkip(skip)
        let open = tiled.indices.filter {
            $0 == startIndex || !skip(tiled[$0])
        }
        let start = open.firstIndex(of: startIndex) ?? 0
        var best = start
        for place in open.indices
        where distance(open[place]) < distance(open[best]) - 1 {
            best = place
        }
        best += extra
        // Content moving forward shows the previous window.
        let way = speed > 0 ? -1 : 1
        let flicked = isFlick(speed)
        if flicked {
            best = way < 0 ? min(best, start + way) : max(best, start + way)
        }
        best = min(max(best, 0), open.count - 1)
        guard best == start else {
            return Landing(index: open[best], flicked: flicked)
        }
        var push = 0
        if flicked {
            push = way
        } else if abs(pushed) >= ScrollStepLatch.trackpadThreshold {
            push = pushed > 0 ? -1 : 1
        }
        let off = push != 0 && !open.indices.contains(start + push)
        return Landing(
            index: startIndex,
            offEnd: off ? push : nil,
            flicked: flicked
        )
    }

    /// The speed each window's landing slide starts at: the fingers'
    /// where it still leads to the window's place, held to what is
    /// left of the way at `rate` (the spring's, per second), so a
    /// window an edge holds never overshoots onto the next screen.
    func launch(
        speed: CGFloat,
        to rest: CGFloat,
        rate: CGFloat
    ) -> [WindowID: CGVector] {
        let from = frames(at: offset)
        let to = frames(at: rest)
        return Dictionary(
            uniqueKeysWithValues: moving.map { id in
                let a = from[id] ?? .zero
                let b = to[id] ?? a
                let left = horizontal ? b.minX - a.minX : b.minY - a.minY
                let most = min(abs(left) * rate, Self.launchLimit)
                let along =
                    left * speed > 0
                    ? min(max(speed, -most), most) : 0
                return (
                    id,
                    horizontal
                        ? CGVector(dx: along, dy: 0)
                        : CGVector(dx: 0, dy: along)
                )
            }
        )
    }

    /// The window a landing on column `index` focuses: the shown
    /// member nearest the start window by centre, as a step there
    /// would (#2619), never one `skip` leaves out.
    func window(
        landingOn index: Int,
        tie: Navigation.TieBreak,
        skipping skip: (WindowID) -> Bool = { _ in false }
    ) -> WindowID {
        let column = tiled[index]
        guard let row, index != startIndex else { return column }
        let frames = frames(at: settled)
        let open = row.shown(of: column).filter { !skip($0) }
        guard let start = frames[tiled[startIndex]] else { return column }
        return Navigation.beside(
            start,
            crossIsY: horizontal,
            candidates: open.compactMap { id in
                frames[id].map { (id, $0) }
            },
            tie: tie
        ) ?? column
    }

    /// `skip` as it reads on a column: every shown member is out.
    func columnSkip(
        _ skip: @escaping (WindowID) -> Bool
    ) -> (WindowID) -> Bool {
        guard let row else { return skip }
        return { row.shown(of: $0).allSatisfy(skip) }
    }

    /// The windows that come to the front as `standIn`'s column
    /// arrives, the stand-in last: its shown members `skip` lets take
    /// the keys, since a raise activates the window's app.
    func raised(
        arriving standIn: WindowID,
        skipping skip: (WindowID) -> Bool
    ) -> [WindowID] {
        let shown = (row?.shown(of: standIn) ?? [standIn])
            .filter { !skip($0) }
        return shown.filter { $0 != standIn }
            + shown.filter { $0 == standIn }
    }

    /// How many windows past an end's own the travel leads, signed
    /// along the row: half a window's distance makes one.
    private var extra: Int {
        guard pitch > 0 else { return 0 }
        let steps = Int((abs(past) / pitch + 0.5).rounded(.down))
        return past > 0 ? -steps : steps
    }

    private func distance(_ index: Int) -> CGFloat {
        abs(offset - rests[index])
    }

    /// A lift fast enough, and going away from the start: one
    /// against the row's end counts, as slow travel does there.
    private func isFlick(_ speed: CGFloat) -> Bool {
        guard abs(speed) >= Self.flick else { return false }
        let atEnd =
            speed > 0
            ? offset >= range.upperBound : offset <= range.lowerBound
        return atEnd || (offset - startOffset) * speed > 0
    }
}
