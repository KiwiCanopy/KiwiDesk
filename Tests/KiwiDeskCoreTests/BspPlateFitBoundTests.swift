import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Where a borrow stops (#3822): the least move that fits, the
/// whole shortfall across both cuts or nothing, and never a cut
/// moved so far that the layout's shape changes. Every context
/// pins its display and `min_window_size` (#531, #660).
@Suite("BSP plate fit bounds (#3822)")
struct BspPlateFitBoundTests {
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let w3 = WindowID(3)
    private let w4 = WindowID(4)

    private func tall(_ size: CGFloat) -> EffectiveSizeBound {
        EffectiveSizeBound(
            height: [
                .init(asked: size - 200, answered: size),
                .init(asked: size - 250, answered: size),
            ]
        )
    }

    private func wide(_ size: CGFloat) -> EffectiveSizeBound {
        EffectiveSizeBound(
            width: [
                .init(asked: size - 200, answered: size),
                .init(asked: size - 250, answered: size),
            ]
        )
    }

    private func context(
        _ bounds: [WindowID: EffectiveSizeBound],
        width: CGFloat = 1200,
        floor: MinSize = 300
    ) -> LayoutContext {
        LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: width, height: 800),
            minWindowSize: floor,
            sizeBounds: bounds
        )
    }

    private func fits(
        _ windows: [WindowID],
        _ context: LayoutContext
    ) -> [BspPlateFit.Write] {
        BspPlateFit.fits(
            windows: windows,
            in: context,
            store: KiwiCore.storedBspRatio
        )
    }

    private func applying(
        _ writes: [BspPlateFit.Write],
        to context: LayoutContext
    ) -> LayoutContext {
        var context = context
        for write in writes {
            context.bspSplits.set(
                write.ratio,
                of: write.owner,
                sideBySide: write.sideBySide
            )
        }
        return context
    }

    private func cells(
        _ windows: [WindowID],
        _ context: LayoutContext
    ) -> [WindowID: CGRect] {
        LayoutEngine.calculate(
            mode: .bsp,
            windows: windows,
            context: context
        )
    }

    private func plated(
        _ windows: [WindowID],
        _ context: LayoutContext
    ) -> Set<WindowID> {
        Set(
            CellPlates.cells(
                slots: cells(windows, context),
                windows: windows,
                parked: [],
                context: context
            ).keys
        )
    }

    @Test("A lender with a floor of its own gives only what fits")
    func leastMoveUnderALendersFloor() throws {
        // The whole move would plate w2, so the search keeps
        // above w2's floor and stops where w3 just fits.
        let windows = [w1, w2, w3]
        let start = context([w2: tall(330), w3: tall(420)])
        let writes = fits(windows, start)
        #expect(writes.count == 1)
        let after = cells(windows, applying(writes, to: start))
        let height = try #require(after[w3]?.height)
        let slack = EffectiveSizeBound.matchTolerance
        #expect(height + slack >= 420)
        #expect(height < 420 + slack)
        #expect((after[w2]?.height ?? 0) + 1 >= 330)
    }

    @Test("A trailing move short of the need, a leading cut too poor")
    func wholeOrNothingAcrossBothCuts() {
        // w4 gives down to 200; w1 holds a floor of 570 and has
        // about 15 to give, short of w3's 450.
        let windows = [w1, w2, w3, w4]
        let start = context(
            [w1: wide(570), w3: wide(450)],
            floor: 200
        )
        #expect(fits(windows, start).isEmpty)
    }

    @Test("A move that would make a run is no borrow")
    func shapeHolds() {
        // w1 at 900 leaves w3 and w4 under two `min_window_size`,
        // so their split would chain into a run.
        let windows = [w1, w2, w3, w4]
        let start = context([w1: wide(900)], width: 1400)
        #expect(BspLayout.zones(for: windows, in: start)?.isEmpty ?? true)
        #expect(fits(windows, start).isEmpty)
    }

    @Test("A cut that already fits takes no second write")
    func enoughStopsAtTheTrailingCut() throws {
        // w4 alone covers w3's 350; w1's leading cut stays put.
        let windows = [w1, w2, w3, w4]
        let start = context([w3: wide(350)], floor: 200)
        let writes = fits(windows, start)
        let write = try #require(writes.first)
        #expect(writes.count == 1)
        #expect(write.owner == w3)
    }

    @Test("A later window moves a split again, one write")
    func laterWindowMovesTheSplitAgain() throws {
        // w2 and w3 share w1's cut; w3 needs more, so its move
        // replaces w2's, and both end unplated.
        let windows = [w1, w2, w3]
        let start = context([w2: wide(600), w3: wide(650)])
        #expect(plated(windows, start) == [w2, w3])
        let writes = fits(windows, start)
        #expect(writes.map(\.owner) == [w1])
        #expect(writes.first?.borrower == w3)
        #expect(plated(windows, applying(writes, to: start)).isEmpty)
    }

    @Test("A run lends nothing to a window outside it")
    func runNeverLends() throws {
        // w2…w5 chain into a run; w1's only cut has it beyond,
        // with room the run could give.
        let windows = [w1, w2, w3, w4, WindowID(5)]
        let start = context([w1: wide(700)])
        let zone = try #require(
            BspLayout.zones(for: windows, in: start)?.first
        )
        #expect(!zone.members.contains(w1))
        #expect(zone.members.contains(w2))
        #expect(fits(windows, start).isEmpty)
    }

    @Test("A partial move stores the ratio the layout draws")
    func partialMoveStoresTheDrawnRatio() throws {
        // w4 has no floor, so the whole trailing move keeps; the
        // layout clamps it at w4's `min_window_size`, and the
        // stored ratio must stop there too.
        let windows = [w1, w2, w3, w4]
        let wide450 = wide(450)
        let start = context([w3: wide450], floor: 200)
        let writes = fits(windows, start)
        let write = try #require(writes.first { $0.owner == w3 })
        let after = applying(writes, to: start)
        let cut = try #require(
            BspLayout.splitOwner(
                of: w3,
                horizontal: true,
                edge: .trailing,
                windows: windows,
                in: after
            )
        )
        let drawn = try #require(cells(windows, after)[w3]?.width)
        let stored = CGFloat(write.ratio) * CGFloat(cut.available)
        #expect(abs(stored - drawn) <= 2 * EffectiveSizeBound.matchTolerance)
    }
}
