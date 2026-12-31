import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// Where a lifted row lands (#4515). The row is the one the
/// owner found the defect on: five half-screen slots, one window
/// four points narrower than its slot.
@Suite("Scrolling row landing after a lift (#4515)")
struct ScrollPanRowLandingTests {
    typealias Anchor = ScrollingParams.Anchor

    private static let row = (1...5).map { WindowID($0) }
    /// 1708 pt of row, so a half slot is 849 and its pitch 859.
    private static let pitch: CGFloat = 859

    private func pan(
        _ anchor: Anchor,
        from start: Int,
        narrow: Int? = 3,
        rest: ScrollRest? = nil
    ) throws -> ScrollPan {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1728, height: 1080),
            gaps: .uniform(10),
            focused: Self.row[start]
        )
        context.scrolling.appBar.visibility = .hidden
        context.scrolling.slotSize = .fraction(0.5)
        context.scrolling.anchor = anchor
        if let narrow {
            context.sizeBounds[Self.row[narrow]] = EffectiveSizeBound(
                width: EffectiveSizeBound.Axis(asked: 849, answered: 845)
            )
        }
        context.scrollRest = rest
        return try #require(ScrollPan(Self.row, in: context))
    }

    @Test("The narrow window is narrower than its slot")
    func fixtureHolds() throws {
        let metrics = try pan(.end, from: 4).metrics
        #expect(metrics.along == 1708)
        #expect(metrics.spans == [849, 849, 849, 845, 849])
    }

    @Test(
        "An unmoved row lands where it started",
        arguments: Anchor.allCases,
        [nil, 0, 1, 3, 4] as [Int?]
    )
    func unmovedStays(anchor: Anchor, narrow: Int?) throws {
        for start in Self.row.indices {
            let pan = try pan(anchor, from: start, narrow: narrow)
            #expect(land(pan, 0) == Self.row[start])
        }
    }

    @Test(
        "A flick against either end stays on the end window",
        arguments: Anchor.allCases
    )
    func flickAtTheEnds(anchor: Anchor) throws {
        var last = try pan(anchor, from: 4)
        last.move(by: -200)
        #expect(land(last, -3000) == Self.row[4])
        var first = try pan(anchor, from: 0)
        first.move(by: 200)
        #expect(land(first, 3000) == Self.row[0])
    }

    @Test(
        "Half the way to the neighbour's rest decides, both ways",
        arguments: [Anchor.center, .start, .end]
    )
    func halfWayDecides(anchor: Anchor) throws {
        let half = Self.pitch / 2
        for (run, index) in [
            (-half + 10, 2), (-half - 10, 3),
            (half - 10, 2), (half + 10, 1),
        ] {
            var pan = try pan(anchor, from: 2)
            pan.move(by: run)
            #expect(land(pan, 0) == Self.row[index])
        }
    }

    /// The third window is in view beside the second, so the row
    /// rests in one place for both: the half counts to the fourth.
    @Test("follow measures from the row as it rests")
    func followFromItsRest() throws {
        let half = Self.pitch / 2
        var near = try pan(.follow, from: 1)
        near.move(by: -half + 10)
        #expect(land(near, 0) == Self.row[1])
        var far = try pan(.follow, from: 1)
        far.move(by: -half - 10)
        #expect(land(far, 0) == Self.row[3])
    }

    @Test(
        "A flick goes one past the start, save one turning back",
        arguments: Anchor.allCases
    )
    func flickSteps(anchor: Anchor) throws {
        var on = try pan(anchor, from: 2)
        on.move(by: -40)
        #expect(land(on, -2000) == Self.row[3])
        var back = try pan(anchor, from: 2)
        back.move(by: -40)
        #expect(land(back, 2000) == Self.row[2])
        // Back exactly where it started counts as turned back too.
        #expect(try land(pan(anchor, from: 2), 2000) == Self.row[2])
    }

    /// Focus on the fourth window with the row held at its end: the
    /// fifth is in view and the row cannot move any further.
    @Test("follow reaches the last window with a flick at the end")
    func followFlickReachesTheLast() throws {
        var pan = try atEnd(last: true)
        #expect(land(pan, 0) == Self.row[3])
        pan.move(by: -200)
        #expect(pan.offset == pan.startOffset)
        #expect(land(pan, -2000) == Self.row[4])
    }

    /// `follow` with the row held at an end and both windows there
    /// in view, the focus on the inner one.
    private func atEnd(last: Bool) throws -> ScrollPan {
        let end = try pan(.follow, from: last ? 4 : 0, narrow: nil)
        return try pan(
            .follow,
            from: last ? 3 : 1,
            narrow: nil,
            rest: ScrollRest(offset: end.offset)
        )
    }

    private func land(_ pan: ScrollPan, _ speed: CGFloat) -> WindowID {
        Self.row[pan.landing(speed: speed).index]
    }

    @Test(
        "Slow travel against a follow row's end counts on",
        arguments: [true, false]
    )
    func endCountsOn(last: Bool) throws {
        let way: CGFloat = last ? -1 : 1
        let inner = Self.row[last ? 3 : 1]
        let outer = Self.row[last ? 4 : 0]
        var pan = try atEnd(last: last)
        let end = pan.offset
        pan.move(by: way * 420)
        #expect(land(pan, 0) == inner)
        pan.move(by: way * 20)
        #expect(land(pan, 0) == outer)
        pan.move(by: way * 5000)
        #expect(land(pan, 0) == outer)
        #expect(pan.offset == end)
    }

    @Test(
        "Turning back drops the extra travel and moves the row at once",
        arguments: [true, false]
    )
    func turningBackDropsTheRest(last: Bool) throws {
        let way: CGFloat = last ? -1 : 1
        var pan = try atEnd(last: last)
        let end = pan.offset
        pan.move(by: way * 700)
        pan.move(by: -way * 5)
        #expect(pan.offset == end - way * 5)
        #expect(land(pan, 0) == Self.row[last ? 3 : 1])
    }

    @Test(
        "A fixed anchor's end counts nothing",
        arguments: [Anchor.center, .start, .end]
    )
    func fixedEndsCountNothing(anchor: Anchor) throws {
        for (start, way) in [(4, -1), (0, 1)] as [(Int, CGFloat)] {
            var pan = try pan(anchor, from: start)
            pan.move(by: way * 2000)
            #expect(pan.past == 0)
            #expect(land(pan, 0) == Self.row[start])
        }
    }

    @Test(
        "A flick off the row's end says so, one from further in stops",
        arguments: Anchor.allCases
    )
    func flickOffTheEnd(anchor: Anchor) throws {
        for (start, way, off) in [(4, -1, 1), (0, 1, -1)]
            as [(Int, CGFloat, Int)]
        {
            var pan = try pan(anchor, from: start, narrow: nil)
            pan.move(by: way * 200)
            let landing = pan.landing(speed: way * 2000)
            #expect(landing.index == start && landing.flicked)
            #expect(landing.offEnd == off)
        }
        var inner = try pan(anchor, from: 3, narrow: nil)
        inner.move(by: -5000)
        let landing = inner.landing(speed: -4000)
        #expect(landing.index == 4 && landing.offEnd == nil)
    }

    @Test("A slow push off the end counts once it is meant")
    func slowPush() throws {
        var last = try pan(.center, from: 4)
        #expect(last.landing(speed: 0).offEnd == nil)
        last.move(by: -10)
        #expect(last.landing(speed: 0).offEnd == nil)
        last.move(by: -30)
        #expect(last.landing(speed: 0).offEnd == 1)
        #expect(!last.landing(speed: 0).flicked)
        // Turned back, the push is gone.
        last.move(by: 1)
        #expect(last.landing(speed: 0).offEnd == nil)
        var inner = try pan(.center, from: 2)
        inner.move(by: 40)
        #expect(inner.landing(speed: 0).offEnd == nil)
    }

    @Test("A window left out is passed over")
    func skipsAreSkipped() throws {
        let skip: (WindowID) -> Bool = { $0 == Self.row[3] }
        var pan = try pan(.center, from: 2, narrow: nil)
        pan.move(by: -40)
        #expect(pan.landing(speed: -2000, skipping: skip).index == 4)
        pan.move(by: -Self.pitch + 40)
        #expect(pan.landing(speed: 0, skipping: skip).index != 3)
    }
}
