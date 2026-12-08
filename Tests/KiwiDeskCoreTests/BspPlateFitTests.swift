import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A plated BSP window borrowing its neighbour's spare room across
/// one split (#3822): the pure fit's arms. Every context pins its
/// display and `min_window_size` (#531, #660). The fixture is a
/// left window beside a column of two, the column's split the one
/// a fit may move.
@Suite("BSP plate fit (#3822)")
struct BspPlateFitTests {
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let w3 = WindowID(3)

    /// A corroborated height floor: two distinct asks answered
    /// with `size`.
    private func tall(_ size: CGFloat) -> EffectiveSizeBound {
        EffectiveSizeBound(
            height: [
                .init(asked: size - 200, answered: size),
                .init(asked: size - 250, answered: size),
            ]
        )
    }

    private func context(
        _ bounds: [WindowID: EffectiveSizeBound],
        width: CGFloat = 1200
    ) -> LayoutContext {
        LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: width, height: 800),
            minWindowSize: 300,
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

    private func plated(
        _ windows: [WindowID],
        _ context: LayoutContext
    ) -> Set<WindowID> {
        let slots = LayoutEngine.calculate(
            mode: .bsp,
            windows: windows,
            context: context
        )
        return Set(
            CellPlates.cells(
                slots: slots,
                windows: windows,
                parked: [],
                context: context
            ).keys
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

    @Test("A plated window borrows its sibling's spare room")
    func fits() throws {
        let start = context([w3: tall(450)])
        let windows = [w1, w2, w3]
        #expect(plated(windows, start) == [w3])
        let writes = fits(windows, start)
        let write = try #require(writes.first)
        #expect(writes.count == 1)
        #expect(write.owner == w2)
        #expect(write.borrower == w3)
        #expect(write.lender == w2)
        #expect(write.sideBySide == false)
        #expect(plated(windows, applying(writes, to: start)).isEmpty)
    }

    @Test("The lender never drops below its own plate floor")
    func lenderKeepsItsFloor() {
        let start = context([w2: tall(350), w3: tall(450)])
        let windows = [w1, w2, w3]
        #expect(plated(windows, start).contains(w3))
        #expect(fits(windows, start).isEmpty)
    }

    @Test("The whole shortfall or nothing")
    func wholeOrNothing() {
        // The lender would fall under `min_window_size` to fit 560.
        let start = context([w3: tall(560)])
        let windows = [w1, w2, w3]
        #expect(plated(windows, start) == [w3])
        #expect(fits(windows, start).isEmpty)
    }

    @Test("A single refusal is no corroborated minimum")
    func refusalDoesNotFit() {
        let refused = EffectiveSizeBound(
            height: [.init(asked: 400, answered: 500)]
        )
        let start = context([w3: refused])
        let windows = [w1, w2, w3]
        #expect(plated(windows, start) == [w3])
        #expect(fits(windows, start).isEmpty)
    }

    @Test("A split whose second side holds more than one window stays")
    func multiWindowSplitStays() {
        // w1 owns split 0, whose rest is the column of two.
        let wide = EffectiveSizeBound(
            width: [
                .init(asked: 500, answered: 700),
                .init(asked: 450, answered: 700),
            ]
        )
        let start = context([w1: wide])
        let windows = [w1, w2, w3]
        #expect(plated(windows, start) == [w1])
        #expect(fits(windows, start).isEmpty)
    }

    @Test("No run member lends or borrows")
    func runMembersStay() throws {
        let w4 = WindowID(4)
        let w5 = WindowID(5)
        let windows = [w1, w2, w3, w4, w5]
        let start = context([w5: tall(500)])
        let zone = try #require(
            BspLayout.zones(for: windows, in: start)?.first
        )
        #expect(zone.members.contains(w5))
        #expect(fits(windows, start).isEmpty)
    }

    @Test("A cell short on both axes plates")
    func bothAxesShortPlates() {
        let both = EffectiveSizeBound(
            width: [
                .init(asked: 500, answered: 700),
                .init(asked: 450, answered: 700),
            ],
            height: tall(500).height
        )
        let start = context([w3: both])
        let windows = [w1, w2, w3]
        #expect(plated(windows, start) == [w3])
        #expect(fits(windows, start).isEmpty)
    }

    @Test("Nothing plated, nothing written")
    func nothingPlated() {
        #expect(fits([w1, w2, w3], context([:])).isEmpty)
    }

    @Test("A named borrower takes its own write alone")
    func borrowerLimitsTheWrites() {
        let start = context([w3: tall(450)])
        let windows = [w1, w2, w3]
        let mine = BspPlateFit.fits(
            windows: windows,
            in: start,
            borrower: w3,
            store: KiwiCore.storedBspRatio
        )
        #expect(mine == fits(windows, start))
        let other = BspPlateFit.fits(
            windows: windows,
            in: start,
            borrower: w1,
            store: KiwiCore.storedBspRatio
        )
        #expect(other.isEmpty)
    }
}
