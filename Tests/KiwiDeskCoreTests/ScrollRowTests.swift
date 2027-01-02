import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// A Scrolling row whose columns hold several windows (#4619),
/// through the layout's own doors.
@Suite("Shared Scrolling columns in the row (#4619)")
struct ScrollRowTests {
    /// Columns [1] [2, 3] [4, 5, 6] [7]. The floor lets a column show
    /// two windows, so the column of three hides one.
    private static let tiled = (1...7).map { WindowID($0) }
    private static let columns = [[1], [2, 3], [4, 5, 6], [7]]
        .map { $0.map { WindowID(UInt32($0)) } }
    private static let walls: [ScreenNeighbors] = [
        ScreenNeighbors(), ScreenNeighbors(right: true),
        ScreenNeighbors(left: true),
        ScreenNeighbors(left: true, right: true, bottom: true),
    ]

    private func id(_ raw: Int) -> WindowID { WindowID(UInt32(raw)) }

    private func context(
        focused: Int,
        walls: ScreenNeighbors = ScreenNeighbors(),
        vertical: Bool = false
    ) -> LayoutContext {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1020, height: 1020),
            gaps: .uniform(10),
            focused: id(focused),
            minWindowSize: 400,
            screenNeighbors: walls
        )
        context.scrolling.slotSize = .points(450)
        context.scrolling.anchor = .center
        context.scrolling.orientation = vertical ? .vertical : .horizontal
        for column in Self.columns where column.count > 1 {
            let label = ColumnID()
            for member in column { context.sharedColumns[member] = label }
        }
        return context
    }

    private func frames(_ context: LayoutContext) -> [WindowID: CGRect] {
        ScrollingLayout().calculateGeometry(for: Self.tiled, in: context)
    }

    private func parkedY(_ context: LayoutContext) -> CGFloat {
        context.bounds.maxY - TilingEngine.stashPeekY
    }

    @Test(
        "A column fills its slot at every edge",
        arguments: [false, true]
    )
    func columnsFollowTheRow(vertical: Bool) throws {
        for walls in Self.walls {
            for focused in 1...7 {
                let context = context(
                    focused: focused,
                    walls: walls,
                    vertical: vertical
                )
                let row = try #require(ScrollRow(Self.tiled, in: context))
                let slots = ScrollingLayout().calculateGeometry(
                    for: row.standIns,
                    in: row.context
                )
                #expect(slots.count == 4)
                try check(context, row, slots, frames(context))
            }
        }
    }

    /// Every shown member fills its column's slot across the row, the
    /// members cover it along the column, and the hidden one is parked.
    private func check(
        _ context: LayoutContext,
        _ row: ScrollRow,
        _ slots: [WindowID: CGRect],
        _ frames: [WindowID: CGRect]
    ) throws {
        let upright = context.scrolling.axisIsHorizontal
        #expect(row.columns == Self.columns)
        for (members, id) in zip(row.columns, row.standIns) {
            let slot = try #require(slots[id])
            let parked = members.filter {
                frames[$0]?.minY == parkedY(context)
            }
            #expect(parked.count == max(members.count - 2, 0))
            #expect(!parked.contains { $0 == context.focused || $0 == id })
            let shown = members.filter { !parked.contains($0) }
            #expect(row.shown(of: id) == shown)
            let drawn = shown.compactMap { frames[$0] }
            for frame in drawn {
                let lead = upright ? frame.minX : frame.minY
                let span = upright ? frame.width : frame.height
                #expect(lead == (upright ? slot.minX : slot.minY))
                #expect(span == (upright ? slot.width : slot.height))
            }
            let union = drawn.reduce(CGRect.null) { $0.union($1) }
            #expect(abs(union.width - slot.width) < 0.01)
            #expect(abs(union.height - slot.height) < 0.01)
            if drawn.count == 2 {
                #expect(drawn[0].intersection(drawn[1]).isEmpty)
            }
        }
    }

    @Test("A hidden member stays parked while its column slides")
    func hiddenMemberNeverMoves() throws {
        for walls in Self.walls {
            let context = context(focused: 2, walls: walls)
            var pan = try #require(ScrollPan(Self.tiled, in: context))
            #expect(!pan.moving.contains(id(6)))
            #expect(pan.moving.count == 6)
            let still = frames(context)
            #expect(pan.frames(at: pan.offset) == still)
            let parked = try #require(still[id(6)])
            #expect(parked.minY == parkedY(context))
            for _ in 0..<40 {
                pan.move(by: -30)
                #expect(pan.frames(at: pan.offset)[id(6)] == parked)
            }
        }
    }

    @Test("A lift lands on the shown window beside the start")
    func landingWindow() throws {
        let context = context(focused: 3)
        let pan = try #require(ScrollPan(Self.tiled, in: context))
        #expect(pan.startIndex == 1)
        // 3 is the lower window of its column, and 5 of its own.
        #expect(pan.window(landingOn: 2, tie: .none) == id(5))
        #expect(
            pan.window(landingOn: 2, tie: .none, skipping: { $0 == id(5) })
                == id(4)
        )
        #expect(pan.window(landingOn: 0, tie: .none) == id(1))
        #expect(pan.window(landingOn: 1, tie: .none) == id(3))
    }

    @Test("A step inside a column leaves the row where it is")
    func stepInsideKeepsTheRow() throws {
        for anchor in ScrollingParams.Anchor.allCases {
            var context = context(focused: 4)
            context.scrolling.anchor = anchor
            let was = frames(context)
            context.scrollRest = ScrollingLayout.viewportRest(
                for: Self.tiled,
                in: context
            )
            context.focused = id(6)
            let now = frames(context)
            for other in [1, 2, 3, 7].map(id) {
                #expect(was[other] == now[other])
            }
            #expect(now[id(6)]?.minX == was[id(4)]?.minX)
            #expect(now[id(4)]?.minY == parkedY(context))
        }
    }

    @Test("The column's mark keeps its name while the row slides")
    func markKeys() throws {
        func marks(_ focused: Int) throws -> [OverflowMark] {
            let cover = try #require(
                RunCover.of(
                    space: SpaceID("1"),
                    mode: .scrolling,
                    tiled: Self.tiled,
                    in: row(focused)
                )
            )
            return OverflowMark.marks(of: cover)
        }
        let base = context(focused: 2)
        func row(_ focused: Int) -> LayoutContext {
            var context = base
            context.focused = id(focused)
            return context
        }
        let first = try #require(try marks(2).first)
        let second = try #require(try marks(4).first)
        #expect(first.windows == [id(6)])
        #expect(first.zoneOrigin != second.zoneOrigin)
        #expect(first.key == second.key)
    }

    @Test("A column takes its widest member's answer")
    func widestAnswer() {
        var context = context(focused: 2)
        context.sizeBounds[id(3)] = EffectiveSizeBound(
            width: [.init(asked: 450, answered: 520)],
            height: []
        )
        let now = frames(context)
        #expect(now[id(2)]?.width == 520)
        #expect(now[id(3)]?.width == 520)
        #expect(now[id(1)]?.width == 450)
    }

    @Test("A member's learned height is its floor")
    func learnedHeight() {
        var context = context(focused: 2)
        context.minWindowSize = 300
        context.sizeBounds[id(3)] = EffectiveSizeBound(
            width: [],
            height: [
                .init(asked: 300, answered: 600),
                .init(asked: 495, answered: 600),
            ]
        )
        let now = frames(context)
        #expect((now[id(3)]?.height ?? 0) >= 600)
    }

    /// At a wall the columns past the edge stack behind the front one.
    @Test("A shared column covers the one behind it as one slot")
    func coversAsOne() throws {
        let context = context(
            focused: 4,
            walls: ScreenNeighbors(left: true, right: true)
        )
        let now = frames(context)
        let shown = Self.tiled.filter { $0 != id(6) }
        func plan(_ columns: [[WindowID]]) -> [WindowID] {
            KiwiCore.scrollingRestorePlan(
                shown,
                focusIndex: 3,
                frames: now,
                on: context.usable,
                columns: columns
            ).floor
        }
        // 1 lies wholly behind the slot of 2 and 3.
        #expect(!plan([]).contains(id(1)))
        #expect(
            plan(
                ColumnID.columns(of: shown, labels: context.sharedColumns)
            ).contains(id(1))
        )
    }

    @Test("An arriving column raises no window a lens leaves out")
    func arrivalRaises() throws {
        let context = context(focused: 2)
        let pan = try #require(ScrollPan(Self.tiled, in: context))
        #expect(
            pan.raised(arriving: id(2), skipping: { _ in false })
                == [id(3), id(2)]
        )
        #expect(
            pan.raised(arriving: id(2), skipping: { $0 == id(2) }) == [id(3)]
        )
        #expect(
            pan.raised(arriving: id(2), skipping: { $0 == id(3) }) == [id(2)]
        )
    }
}
