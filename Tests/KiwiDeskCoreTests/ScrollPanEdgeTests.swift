import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// A Scrolling row under the fingers beside an edge it may not cross
/// (#4515): which window comes to the front, and how fast each one
/// is let go.
@Suite("Scrolling row at a walled edge (#4515)")
struct ScrollPanEdgeTests {
    private static let row = (1...4).map { WindowID($0) }

    private func context(
        share: Double,
        left: Bool = false,
        right: Bool = false,
        from start: Int = 1
    ) -> LayoutContext {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1728, height: 1080),
            gaps: .uniform(10),
            focused: Self.row[start]
        )
        context.scrolling.appBar.visibility = .hidden
        context.scrolling.slotSize = .fraction(share)
        context.scrolling.anchor = .center
        context.screenNeighbors.left = left
        context.screenNeighbors.right = right
        return context
    }

    private func pan(
        share: Double,
        left: Bool = false,
        right: Bool = false,
        from start: Int = 1
    ) throws -> ScrollPan {
        try #require(
            ScrollPan(
                Self.row,
                in: context(
                    share: share,
                    left: left,
                    right: right,
                    from: start
                )
            )
        )
    }

    /// Moves in small steps, as fingers do; answers every raise.
    private func raises(
        _ pan: inout ScrollPan,
        by run: CGFloat,
        skipping skip: @escaping (WindowID) -> Bool = { _ in false }
    ) -> [WindowID] {
        var seen: [WindowID] = []
        for _ in 0..<Int(abs(run) / 4) {
            pan.move(by: run > 0 ? 4 : -4)
            pan.arrival(skipping: skip).map { seen.append($0) }
        }
        return seen
    }

    @Test("Open edges raise nothing before the lift", arguments: [0.6, 0.8])
    func openEdges(share: Double) throws {
        var on = try pan(share: share)
        #expect(raises(&on, by: -1500).isEmpty)
        var back = try pan(share: share)
        #expect(raises(&back, by: 1500).isEmpty)
    }

    @Test("Between two walls the cover decides")
    func coverDecides() throws {
        // 60 % slots cover a third on contact, 75 % ones two thirds.
        var narrow = try pan(share: 0.6, left: true, right: true)
        #expect(raises(&narrow, by: -900) == [Self.row[2]])
        var wide = try pan(share: 0.75, left: true, right: true)
        #expect(raises(&wide, by: -1200).isEmpty)
    }

    @Test("One wall raises at its own end only")
    func oneWall() throws {
        var on = try pan(share: 0.8, left: true)
        #expect(raises(&on, by: -1300) == [Self.row[2]])
        var back = try pan(share: 0.8, left: true)
        #expect(raises(&back, by: 1300).isEmpty)
    }

    @Test("Turning back raises nothing again, the other side does")
    func decidedOnce() throws {
        var pan = try pan(share: 0.6, left: true, right: true)
        #expect(raises(&pan, by: -900) == [Self.row[2]])
        #expect(raises(&pan, by: 900).isEmpty)
        #expect(raises(&pan, by: -900).isEmpty)
        #expect(raises(&pan, by: 1800) == [Self.row[0]])
    }

    @Test("A window left out is not raised")
    func skipped() throws {
        var pan = try pan(share: 0.6, left: true, right: true)
        #expect(raises(&pan, by: -900, skipping: { _ in true }).isEmpty)
    }

    @Test("Two walls and full-width slots leave nothing to move")
    func fullSlotsStay() throws {
        let walled = context(share: 1, left: true, right: true)
        #expect(ScrollPan(Self.row, in: walled) == nil)
        _ = try pan(share: 1)
        #expect(
            ScrollPan(
                [Self.row[0]],
                in: LayoutContext(
                    bounds: CGRect(x: 0, y: 0, width: 800, height: 600)
                )
            ) == nil
        )
    }

    @Test("A window an edge holds is let go at rest")
    func pinnedKeepsNoSpeed() throws {
        var pan = try pan(share: 0.6, left: true, right: true)
        pan.move(by: -600)
        let rest = pan.rest(landingOn: 2)
        let speeds = pan.launch(speed: -3000, to: rest, rate: 12)
        #expect(speeds[Self.row[1]]?.dx == 0)
        let moving = try #require(speeds[Self.row[2]]?.dx)
        #expect(moving < 0 && moving >= -3000)
        // Away from the landing: no speed at all.
        let away = pan.launch(speed: 3000, to: rest, rate: 12)
        #expect(away.values.allSatisfy { $0 == .zero })
        // Close to it, the way left bounds the speed.
        let left = abs(rest - pan.offset)
        #expect(
            pan.launch(speed: -9000, to: rest, rate: 1)
                .values.allSatisfy { abs($0.dx) <= left + 0.01 }
        )
    }

    /// Its top edge is macOS's own wall, on every screen (#139).
    @Test("A vertical row raises at its top alone, and slides upright")
    func verticalRow() throws {
        var upright = context(share: 0.6)
        upright.scrolling.orientation = .vertical
        var on = try #require(ScrollPan(Self.row, in: upright))
        var back = on
        #expect(raises(&on, by: -500) == [Self.row[2]])
        #expect(raises(&back, by: 500).isEmpty)
        let speed = on.launch(
            speed: -3000,
            to: on.rest(landingOn: 2),
            rate: 12
        )
        let moving = try #require(speed[Self.row[2]])
        #expect(moving.dx == 0 && moving.dy < 0)
    }
}
