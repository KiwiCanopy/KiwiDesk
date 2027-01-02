import CoreGraphics

/// A Scrolling row under the fingers (#4515): where it is, where
/// it may rest, and which window comes to the front at an edge the
/// row may not cross. Built from the layout's own metrics and rests,
/// measured once as the fingers start. Pure.
struct ScrollPan {
    /// Every tiled window, as the pass hands them in.
    let windows: [WindowID]
    /// The window each column stands in the row as (`ScrollRow`):
    /// the row's own windows where none is shared.
    let tiled: [WindowID]
    /// Nil where every window has a column of its own.
    let row: ScrollRow?
    let context: LayoutContext
    let metrics: ScrollingLayout.Metrics
    /// The offset the row rests at with each window focused.
    let rests: [CGFloat]
    let range: ClosedRange<CGFloat>
    /// The window the pan starts from: the row's subject, else the
    /// one the rest remembers while a float holds the focus.
    let startIndex: Int
    /// Windows past the one an end of the row lands on. `follow`
    /// rests every window in view there in one place, so the row
    /// cannot move to them; a fixed anchor has none.
    let ends: (first: Int, last: Int)

    /// Where the row rests before the pan, which the pan leaves alone.
    let settled: CGFloat
    private(set) var startOffset: CGFloat
    private(set) var offset: CGFloat
    /// Travel against the row's end that counts towards `ends`.
    private(set) var past: CGFloat = 0
    /// Travel against the row's end, counted or not.
    private(set) var pushed: CGFloat = 0
    /// Windows whose arrival at a walled edge is decided.
    private var decided: Set<WindowID> = []

    /// Nil for a row with nowhere to go: a lone window, and slots
    /// two walls hold in place.
    init?(_ windows: [WindowID], in context: LayoutContext) {
        let row = ScrollRow(windows, in: context)
        let tiled = row?.standIns ?? windows
        let context = row?.context ?? context
        guard tiled.count > 1 else { return nil }
        let metrics = ScrollingLayout.metrics(
            for: tiled,
            context: context,
            area: context.usable,
            horizontal: context.scrolling.axisIsHorizontal
        )
        let settled = ScrollingLayout.drawnOffset(metrics, context: context)
        let rests = tiled.indices.map {
            Self.rest($0, tiled, metrics, context, from: settled)
        }
        let start =
            (metrics.subject ?? context.scrollRest?.slot?.window)
            .flatMap(tiled.firstIndex(of:))
            ?? tiled.indices.min {
                abs(rests[$0] - settled) < abs(rests[$1] - settled)
            } ?? 0
        self.windows = windows
        self.tiled = tiled
        self.row = row
        self.context = context
        self.metrics = metrics
        self.rests = rests
        startIndex = start
        range = (rests.min() ?? settled)...(rests.max() ?? settled)
        ends = Self.ends(of: rests, start: start)
        self.settled = settled
        startOffset = settled
        offset = settled
        guard canMove else { return nil }
    }

    /// Starts from where the row is drawn: a slide it catches.
    mutating func start(at drawn: CGFloat) {
        offset = held(drawn)
        startOffset = offset
    }

    /// Moves the row by `run`, held in its range. Travel against an
    /// end counts on towards the windows past it, and is dropped the
    /// moment the fingers turn back, so the row never lags them.
    mutating func move(by run: CGFloat) {
        if pushed * run < 0 {
            past = 0
            pushed = 0
        }
        let wanted = offset + run
        offset = held(wanted)
        pushed += wanted - offset
        past = min(
            max(pushed, -CGFloat(ends.last) * pitch),
            CGFloat(ends.first) * pitch
        )
    }

    /// Every window's frame with the row at `offset`.
    func frames(at offset: CGFloat) -> [WindowID: CGRect] {
        let slots = slots(at: offset)
        return row?.expand(slots) ?? slots
    }

    /// The windows that move with the row: every one but those a
    /// shared column hides.
    var moving: [WindowID] {
        guard let row else { return tiled }
        return tiled.flatMap(row.shown(of:))
    }

    /// Each column's slot with the row at `offset`.
    private func slots(at offset: CGFloat) -> [WindowID: CGRect] {
        ScrollingLayout().frames(
            windows: tiled,
            area: context.usable,
            horizontal: horizontal,
            offset: offset,
            metrics: metrics,
            neighbors: context.screenNeighbors
        )
    }

    var horizontal: Bool { context.scrolling.axisIsHorizontal }

    /// Where the landing pass rests the row on window `index`; the
    /// start window goes back to the rest it had, a float's focus
    /// beside it included.
    func rest(landingOn index: Int) -> CGFloat {
        index == startIndex ? settled : rests[index]
    }

    /// The distance from the start to a neighbour, gap included.
    var pitch: CGFloat {
        let low = min(startIndex, metrics.positions.count - 2)
        return metrics.positions[low + 1] - metrics.positions[low]
    }

    /// The offset a drawn row stands at, read off a window neither
    /// end holds; nil where every window is held.
    func offset(drawn: [WindowID: CGRect]) -> CGFloat? {
        let area = context.usable
        for (index, id) in tiled.enumerated() {
            guard let frame = drawn[id] else { continue }
            let lead =
                horizontal
                ? frame.minX - area.minX : frame.minY - area.minY
            if lead > 1, lead + metrics.spans[index] < metrics.along - 1 {
                return lead - metrics.positions[index]
            }
        }
        return nil
    }

    // MARK: - The edge raise

    /// How much of the window in front an arriving one may cover as
    /// it is raised: above it, the raise waits for the lift.
    static let coverLimit: CGFloat = 0.55

    /// The window that comes to the front now: one sliding over its
    /// neighbour, which an edge the row may not cross holds in place.
    /// Each arriving window is decided once, on contact.
    mutating func arrival(
        skipping skip: @escaping (WindowID) -> Bool = { _ in false }
    ) -> WindowID? {
        let skip = columnSkip(skip)
        let run = offset - startOffset
        let walls = ScrollingLayout.blockedEdges(
            context.screenNeighbors,
            horizontal: horizontal
        )
        // Content moving forward leaves by the trailing edge.
        guard run != 0, run > 0 ? walls.trailing : walls.leading
        else { return nil }
        let way = run > 0 ? -1 : 1
        let now = slots(at: offset)
        let before = slots(at: startOffset)
        var raise: WindowID?
        var index = startIndex + way
        while tiled.indices.contains(index) {
            let id = tiled[index]
            guard let frame = now[id], let rest = before[id],
                let front = now[tiled[index - way]],
                abs(lead(frame) - lead(rest)) > 1
            else { break }
            let shared = frame.intersection(front)
            if !shared.isNull, span(shared) > 1, !decided.contains(id) {
                decided.insert(id)
                let fits = span(shared) <= Self.coverLimit * span(front)
                if fits, !skip(id) { raise = id }
            }
            index += way
        }
        return raise
    }

    private func lead(_ frame: CGRect) -> CGFloat {
        horizontal ? frame.minX : frame.minY
    }

    private func span(_ frame: CGRect) -> CGFloat {
        horizontal ? frame.width : frame.height
    }

    // MARK: - Measuring

    private func held(_ offset: CGFloat) -> CGFloat {
        min(max(offset, range.lowerBound), range.upperBound)
    }

    /// Whether half a screen of travel moves any window.
    private var canMove: Bool {
        let still = slots(at: offset)
        return [-metrics.along / 2, metrics.along / 2].contains { run in
            let moved = slots(at: held(offset + run))
            return tiled.contains { id in
                guard let a = still[id], let b = moved[id] else {
                    return false
                }
                return abs(lead(a) - lead(b)) > 1
            }
        }
    }

    private static func rest(
        _ index: Int,
        _ tiled: [WindowID],
        _ metrics: ScrollingLayout.Metrics,
        _ context: LayoutContext,
        from offset: CGFloat
    ) -> CGFloat {
        ScrollingLayout.offset(
            anchor: context.scrolling.anchor,
            previous: ScrollRest(offset: offset),
            focus: tiled[index],
            along: metrics.along,
            size: metrics.spans[index],
            rowLength: metrics.rowLength,
            focusedPos: metrics.positions[index]
        )
    }

    private static func ends(
        of rests: [CGFloat],
        start: Int
    ) -> (first: Int, last: Int) {
        func landed(at stop: CGFloat?) -> Int? {
            let tied = rests.indices.filter { index in
                stop.map { abs(rests[index] - $0) <= 1 } ?? false
            }
            return tied.contains(start) ? start : tied.first
        }
        return (
            landed(at: rests.max()) ?? 0,
            landed(at: rests.min()).map { rests.count - 1 - $0 } ?? 0
        )
    }
}
