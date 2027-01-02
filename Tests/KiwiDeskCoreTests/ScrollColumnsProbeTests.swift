import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// Whether a column's own "+n" run composes with a row that slides
/// past the screen's edges (#4619, step 1).
@Suite("Scrolling columns composed with their runs (#4619)")
struct ScrollColumnsProbeTests {
    private static let row = (1...5).map { WindowID($0) }

    private struct Shape {
        var size: ScrollSize = .points(400)
        var gap: CGFloat = 10
        var floor: MinSize = 300
        var width: CGFloat = 1020
    }

    /// The sizes `ScrollingLayoutTests`, `ScrollingBlockedEdgeTests`
    /// and the `ScrollPan` suites pin.
    private static let shapes: [Shape] = [
        Shape(gap: 0), Shape(), Shape(size: .points(800), width: 1920),
        Shape(size: .auto, width: 1920),
        Shape(size: .fraction(0.05), width: 1000),
        Shape(size: .fraction(0.5), width: 1728),
        Shape(size: .fraction(0.6), width: 1728),
        Shape(size: .fraction(1), width: 1728),
        Shape(floor: 2000),
    ]

    private static let walls: [ScreenNeighbors] = [
        ScreenNeighbors(), ScreenNeighbors(right: true),
        ScreenNeighbors(left: true),
        ScreenNeighbors(left: true, right: true, bottom: true),
    ]

    private func context(
        _ shape: Shape,
        focused: WindowID?,
        walls: ScreenNeighbors = ScreenNeighbors(),
        vertical: Bool = false
    ) -> LayoutContext {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: shape.width, height: 1080),
            gaps: .uniform(10),
            focused: focused
        )
        context.scrolling.appBar.visibility = .hidden
        context.scrolling.slotSize = shape.size
        context.scrolling.orientation = vertical ? .vertical : .horizontal
        context.gaps.inner.horizontal = shape.gap
        context.minWindowSize = shape.floor
        context.screenNeighbors = walls
        return context
    }

    /// Every context the sweep compares, one window per column.
    private func sweep(
        _ body: ([WindowID], LayoutContext) -> Void
    ) {
        let bound = EffectiveSizeBound(
            width: [.init(asked: 849, answered: 845)],
            height: [.init(asked: 400, answered: 380)]
        )
        let rests: [ScrollRest?] = [
            nil, ScrollRest(offset: -180), ScrollRest(offset: -1000),
            ScrollRest(
                offset: -400,
                focus: Self.row[1],
                position: 410,
                restingOn: .trailing
            ),
        ]
        for shape in Self.shapes {
            for walls in Self.walls {
                for vertical in [false, true] {
                    for count in [1, 2, 3, 5] {
                        let tiled = Array(Self.row.prefix(count))
                        for focused in [nil] + tiled.map(Optional.some) {
                            var context = context(
                                shape,
                                focused: focused,
                                walls: walls,
                                vertical: vertical
                            )
                            for anchor in ScrollingParams.Anchor.allCases {
                                context.scrolling.anchor = anchor
                                for rest in rests {
                                    context.scrollRest = rest
                                    context.sizeBounds = [:]
                                    body(tiled, context)
                                    context.sizeBounds = [tiled[0]: bound]
                                    body(tiled, context)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @Test("One window per column gives today's frames exactly")
    func singlesAreUnchanged() {
        var compared = 0
        var different = 0
        sweep { tiled, context in
            compared += 1
            let probe = ScrollColumnsProbe(tiled, joined: [], in: context)
            let today = ScrollingLayout().calculateGeometry(
                for: tiled,
                in: context
            )
            if probe.frames() != today { different += 1 }
        }
        #expect(compared > 30_000)
        #expect(different == 0)
    }

    @Test("One window per column pans as today")
    func singlesPanUnchanged() {
        var compared = 0
        var different = 0
        sweep { tiled, context in
            guard context.scrollRest == nil else { return }
            var today = ScrollPan(tiled, in: context)
            let probe = ScrollColumnsProbe(tiled, joined: [], in: context)
            var composed = probe.pan()
            if (today == nil) != (composed == nil) { different += 1 }
            for run in [-250, -900, 1600] as [CGFloat] {
                today?.move(by: run)
                composed?.move(by: run)
                guard let today, let composed else { continue }
                compared += 1
                let drawn = probe.expand(composed.frames(at: composed.offset))
                if drawn != today.frames(at: today.offset)
                    || composed.landing(speed: 0) != today.landing(speed: 0)
                {
                    different += 1
                }
            }
        }
        #expect(compared > 5_000)
        #expect(different == 0)
    }

    /// Columns [1] [2, 3] [4, 5, 6] [7]. The floor lets a column show
    /// two windows, so the column of three hides one.
    private static let mixed = (1...7).map { WindowID($0) }
    private static let joined = Set([3, 5, 6].map { WindowID($0) })

    private func mixedContext(
        focused: Int,
        walls: ScreenNeighbors,
        vertical: Bool = false
    ) -> LayoutContext {
        var context = context(
            Shape(floor: 400),
            focused: WindowID(UInt32(focused)),
            walls: walls,
            vertical: vertical
        )
        context.bounds = CGRect(x: 0, y: 0, width: 1020, height: 1020)
        context.scrolling.slotSize = .points(450)
        context.scrolling.anchor = .center
        return context
    }

    @Test(
        "Columns of two and three keep the row's slots at every edge",
        arguments: [false, true]
    )
    func columnsFollowTheRow(vertical: Bool) throws {
        for walls in Self.walls {
            for focused in 1...7 {
                let context = mixedContext(
                    focused: focused,
                    walls: walls,
                    vertical: vertical
                )
                let probe = ScrollColumnsProbe(
                    Self.mixed,
                    joined: Self.joined,
                    in: context
                )
                let slots = ScrollingLayout().calculateGeometry(
                    for: probe.standIns,
                    in: probe.rowContext
                )
                try check(probe, slots: slots, frames: probe.frames())
            }
        }
    }

    /// Every shown member fills its column's slot across the row, the
    /// members cover it along the column, and the hidden one is parked.
    private func check(
        _ probe: ScrollColumnsProbe,
        slots: [WindowID: CGRect],
        frames: [WindowID: CGRect]
    ) throws {
        let upright = probe.context.scrolling.axisIsHorizontal
        for (members, id) in zip(probe.columns, probe.standIns) {
            let slot = try #require(slots[id])
            let parked = members.filter {
                frames[$0]?.minY == parkedY(probe.context)
            }
            #expect(parked.count == max(members.count - 2, 0))
            #expect(!parked.contains { $0 == probe.context.focused })
            let shown = members.filter { !parked.contains($0) }
                .compactMap { frames[$0] }
            for frame in shown {
                let lead = upright ? frame.minX : frame.minY
                let span = upright ? frame.width : frame.height
                #expect(lead == (upright ? slot.minX : slot.minY))
                #expect(span == (upright ? slot.width : slot.height))
            }
            let union = shown.reduce(CGRect.null) { $0.union($1) }
            #expect(abs(union.width - slot.width) < 0.01)
            #expect(abs(union.height - slot.height) < 0.01)
            if shown.count == 2 {
                #expect(shown[0].intersection(shown[1]).isEmpty)
            }
        }
    }

    private func parkedY(_ context: LayoutContext) -> CGFloat {
        context.bounds.maxY - TilingEngine.stashPeekY
    }

    /// The doubt step 1 was for: a hidden member has one owner, the
    /// run, however far the row slides.
    @Test("A hidden member stays parked while its column slides")
    func hiddenMemberNeverMoves() throws {
        for walls in Self.walls {
            let context = mixedContext(focused: 2, walls: walls)
            let probe = ScrollColumnsProbe(
                Self.mixed,
                joined: Self.joined,
                in: context
            )
            var pan = try #require(probe.pan())
            let parked = try #require(probe.frames()[WindowID(6)])
            #expect(parked.minY == parkedY(context))
            for _ in 0..<40 {
                pan.move(by: -30)
                let slots = pan.frames(at: pan.offset)
                let frames = probe.expand(slots)
                #expect(frames[WindowID(6)] == parked)
                try check(probe, slots: slots, frames: frames)
            }
            // The row ends on a column, never on a hidden window.
            let landed = pan.tiled[pan.landing(speed: 0).index]
            #expect(probe.standIns.contains(landed))
        }
    }

    @Test("A step inside a column leaves the row where it is")
    func stepInsideKeepsTheRow() throws {
        for anchor in ScrollingParams.Anchor.allCases {
            var context = mixedContext(focused: 4, walls: .init())
            context.scrolling.anchor = anchor
            let before = ScrollColumnsProbe(
                Self.mixed,
                joined: Self.joined,
                in: context
            )
            context.scrollRest = ScrollingLayout.viewportRest(
                for: before.standIns,
                in: before.rowContext
            )
            context.focused = WindowID(6)
            let after = ScrollColumnsProbe(
                Self.mixed,
                joined: Self.joined,
                in: context
            )
            let was = before.frames()
            let now = after.frames()
            for id in [1, 2, 3, 7].map({ WindowID($0) }) {
                #expect(was[id] == now[id])
            }
            #expect(now[WindowID(6)]?.minX == was[WindowID(4)]?.minX)
            #expect(now[WindowID(4)]?.minY == parkedY(context))
        }
    }

    /// What does not compose by itself: at a wall, columns past the
    /// edge stack behind the front one, and its inner gap shows them.
    @Test("At a wall a shared column's gap uncovers the one behind")
    func gapAtTheWall() throws {
        let context = mixedContext(
            focused: 2,
            walls: ScreenNeighbors(left: true, right: true)
        )
        let probe = ScrollColumnsProbe(
            Self.mixed,
            joined: Self.joined,
            in: context
        )
        var pan = try #require(probe.pan())
        // Focus the column of three; the single one waits behind it.
        pan.move(by: -2000)
        let frames = probe.expand(pan.frames(at: pan.rests[2]))
        let top = try #require(frames[WindowID(4)])
        let low = try #require(frames[WindowID(5)])
        let behind = try #require(frames[WindowID(7)])
        let gap = CGRect(
            x: top.minX,
            y: top.maxY,
            width: top.width,
            height: low.minY - top.maxY
        )
        #expect(abs(gap.height - 10) < 0.01)
        let seen = gap.intersection(behind)
        #expect(seen.width > 100)
        #expect(abs(seen.height - 10) < 0.01)
    }
}
