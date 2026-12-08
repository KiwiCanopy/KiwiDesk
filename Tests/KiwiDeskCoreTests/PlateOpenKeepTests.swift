import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// An opened plate's window stays where it opened (#3808): the
/// ledger records the frame the window opened at, never a held
/// park, and the next pass keeps it while the cell and size hold,
/// for its opener alone. Pure engine and layout calls; each
/// context pins its display and `min_window_size` (#531, #660).
@Suite("Plate open keep (#3808)")
@MainActor
struct PlateOpenKeepTests {
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let cell = CGRect(x: 600, y: 0, width: 300, height: 800)
    private let park = CGRect(x: 1700, y: 1000, width: 500, height: 800)
    private let open = CGRect(x: 400, y: 0, width: 500, height: 800)

    /// A BSP pair where `w1`'s app refuses below 800 pt wide.
    private func context(kept: PlateOpening.Kept?) -> LayoutContext {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1200, height: 800),
            minWindowSize: 300,
            sizeBounds: [
                w1: EffectiveSizeBound(
                    width: [
                        .init(asked: 600, answered: 800),
                        .init(asked: 550, answered: 800),
                    ]
                )
            ]
        )
        context.focused = w1
        context.plateOpener = w1
        context.plateOpened = kept
        return context
    }

    private func opened(_ kept: PlateOpening.Kept?) -> CGRect? {
        let context = context(kept: kept)
        let cells = LayoutEngine.calculate(
            mode: .bsp,
            windows: [w1, w2],
            context: context
        )
        return CellPlates.resolve(
            slots: cells,
            issued: cells,
            windows: [w1, w2],
            parked: [],
            context: context
        ).frames[w1]
    }

    private func plateCell() -> CGRect? {
        let context = context(kept: nil)
        let cells = LayoutEngine.calculate(
            mode: .bsp,
            windows: [w1, w2],
            context: context
        )
        return CellPlates.cells(
            slots: cells,
            windows: [w1, w2],
            parked: [],
            context: context
        )[w1]
    }

    @Test("A kept frame wins while its cell and size hold")
    func keptFrameWins() throws {
        let fresh = try #require(opened(nil))
        let cell = try #require(plateCell())
        let moved = fresh.offsetBy(dx: -37, dy: 0)
        let kept = PlateOpening.Kept(window: w1, cell: cell, frame: moved)
        #expect(fresh != moved)
        #expect(opened(kept) == moved)
    }

    @Test("A kept frame for another window, cell or size is re-picked")
    func staleKeepIsRepicked() throws {
        let fresh = try #require(opened(nil))
        let cell = try #require(plateCell())
        let moved = fresh.offsetBy(dx: -37, dy: 0)
        let otherWindow = PlateOpening.Kept(
            window: w2,
            cell: cell,
            frame: moved
        )
        let otherCell = PlateOpening.Kept(
            window: w1,
            cell: cell.offsetBy(dx: 0, dy: 40),
            frame: moved
        )
        let otherSize = PlateOpening.Kept(
            window: w1,
            cell: cell,
            frame: CGRect(
                origin: moved.origin,
                size: CGSize(width: 50, height: 50)
            )
        )
        let sideways = PlateOpening.Kept(
            window: w1,
            cell: cell.offsetBy(dx: 40, dy: 0),
            frame: moved
        )
        let wider = PlateOpening.Kept(
            window: w1,
            cell: CGRect(
                origin: cell.origin,
                size: CGSize(width: cell.width + 40, height: cell.height)
            ),
            frame: moved
        )
        let taller = PlateOpening.Kept(
            window: w1,
            cell: CGRect(
                origin: cell.origin,
                size: CGSize(width: cell.width, height: cell.height + 40)
            ),
            frame: moved
        )
        #expect(opened(otherWindow) == fresh)
        #expect(opened(otherCell) == fresh)
        #expect(opened(sideways) == fresh)
        #expect(opened(wider) == fresh)
        #expect(opened(taller) == fresh)
        #expect(opened(otherSize) == fresh)
    }

    @Test("An opening play records where the plate flies, not the park")
    func playRecordsItsTarget() {
        let engine = TilingEngine()
        engine.plateLedger.plays = true
        engine.plateLedger.states[w1] = .parked
        engine.plateLedger.issued[w1] = park
        _ = engine.holdingPlateMotion(
            [w1: open],
            plates: [w1: cell],
            windows: [w1],
            focused: w1
        )
        // Held: nothing is kept, so the hold's park is never read
        // as the open frame.
        #expect(engine.isPlateHeld(w1))
        #expect(engine.openedPlate(w1) == nil)
        engine.releasePlateHold(w1)
        #expect(
            engine.openedPlate(w1)
                == PlateOpening.Kept(window: w1, cell: cell, frame: open)
        )
    }

    @Test("An unheld open records its frame and a park clears it")
    func unheldOpenRecordsAndParkClears() {
        let engine = TilingEngine()
        _ = engine.holdingPlateMotion(
            [w1: open],
            plates: [w1: cell],
            windows: [w1],
            focused: w1
        )
        #expect(engine.openedPlate(w1)?.frame == open)
        _ = engine.holdingPlateMotion(
            [w1: park],
            plates: [w1: cell],
            windows: [w1],
            focused: nil
        )
        #expect(engine.openedPlate(w1) == nil)
        #expect(engine.plateLedger.openAt[w1] == nil)
    }

    @Test("A focus onto a parked window or off an open one crosses")
    func focusCrossesThePlate() {
        let core = makeTestCore()
        let w3 = WindowID(3)
        #expect(!core.focusCrossesPlate(to: w1))
        core.tiler.plateLedger.states[w1] = .parked
        #expect(core.focusCrossesPlate(to: w1))
        #expect(!core.focusCrossesPlate(to: w2))
        core.tiler.plateLedger.states[w1] = .opened
        // The open window's own focus crosses nothing; any other
        // focus folds it.
        #expect(!core.focusCrossesPlate(to: w1))
        #expect(core.focusCrossesPlate(to: w3))
    }
}
