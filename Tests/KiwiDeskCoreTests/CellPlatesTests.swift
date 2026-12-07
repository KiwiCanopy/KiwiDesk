import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Window or plate per cell (#3808): a split layout's cut follows
/// `min_window_size` alone, and a window whose cell is under its
/// app's own minimum is plated — parked behind its plate, or
/// opened at its own size while it has focus. Every context pins
/// its display and `min_window_size` (#531, #660).
@Suite("Cell plates (#3808)")
struct CellPlatesTests {
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)

    /// A corroborated width floor: two distinct asks answered with
    /// `size`.
    private func floor(_ size: CGFloat) -> EffectiveSizeBound {
        EffectiveSizeBound(
            width: [
                .init(asked: size - 200, answered: size),
                .init(asked: size - 250, answered: size),
            ]
        )
    }

    private func context(
        bounds: [WindowID: EffectiveSizeBound],
        focused: WindowID? = nil
    ) -> LayoutContext {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1200, height: 800),
            minWindowSize: 300,
            sizeBounds: bounds
        )
        context.focused = focused
        context.plateOpener = focused
        return context
    }

    private func slots(
        _ mode: LayoutMode,
        _ context: LayoutContext
    ) -> [WindowID: CGRect] {
        LayoutEngine.calculate(
            mode: mode,
            windows: [w1, w2],
            context: context
        )
    }

    private func resolve(
        _ mode: LayoutMode,
        _ context: LayoutContext,
        parked: Set<WindowID> = []
    ) -> CellPlates.Resolved {
        let cells = slots(mode, context)
        return CellPlates.resolve(
            slots: cells,
            issued: cells,
            windows: [w1, w2],
            parked: parked,
            context: context
        )
    }

    @Test("Only the split layouts plate")
    func splitLayoutsPlate() {
        let splits: Set<LayoutMode> = [.bsp, .stack, .track, .grid]
        for mode in LayoutMode.allCases {
            let plates = CellPlates.applies(to: mode)
            #expect(plates == splits.contains(mode))
        }
    }

    private static let splits: [LayoutMode] = [
        .bsp, .stack, .track, .grid,
    ]

    @Test("An app's minimum never moves the cut", arguments: splits)
    func cutStays(mode: LayoutMode) {
        let bare = slots(mode, context(bounds: [:]))
        let floored = slots(mode, context(bounds: [w2: floor(900)]))
        #expect(bare == floored)
    }

    @Test("A cell under its window's floor plates, and the window parks")
    func underFloorPlates() throws {
        let context = context(bounds: [w2: floor(900)])
        let cells = slots(.bsp, context)
        let resolved = resolve(.bsp, context)
        #expect(Set(resolved.plates.keys) == [w2])
        #expect(resolved.plates[w2] == cells[w2])
        let parked = try #require(resolved.frames[w2])
        #expect(parked.width == 900)
        #expect(parked != cells[w2])
        #expect(resolved.frames[w1] == cells[w1])
    }

    @Test("A focused plated window opens at its size over its cell")
    func focusedOpens() throws {
        let context = context(bounds: [w2: floor(900)], focused: w2)
        let cell = try #require(slots(.bsp, context)[w2])
        let opened = try #require(resolve(.bsp, context).frames[w2])
        #expect(opened.width == 900)
        #expect(opened.contains(cell))
        #expect(context.usable.contains(opened))
    }

    @Test("A Space's focus the user left parks, and reads as parked")
    @MainActor
    func leftFocusParks() throws {
        var context = context(bounds: [w2: floor(900)], focused: w2)
        context.plateOpener = nil
        let cell = try #require(slots(.bsp, context)[w2])
        let frame = try #require(resolve(.bsp, context).frames[w2])
        #expect(frame.origin != cell.origin)
        let parked = TilingEngine.platedParked(
            (Space(id: "1", mode: .bsp), [w1, w2], context),
            behind: []
        )
        #expect(parked == [w2])
    }

    @Test("One refusal alone plates its cell (#2774)")
    func refusalAlonePlates() {
        let refused = EffectiveSizeBound(
            width: [.init(asked: 400, answered: 900)]
        )
        let resolved = resolve(.bsp, context(bounds: [w2: refused]))
        #expect(Set(resolved.plates.keys) == [w2])
    }

    @Test("A floor the cell holds plates nothing")
    func fittingFloorPlatesNothing() {
        let resolved = resolve(.bsp, context(bounds: [w2: floor(400)]))
        #expect(resolved.plates.isEmpty)
    }

    @Test("A forced pass asks every window at its cell")
    func forcedPassAsksTheCell() {
        var context = context(bounds: [w2: floor(900)])
        context.probesBeyondBounds = true
        let resolved = resolve(.bsp, context)
        #expect(resolved.plates.isEmpty)
        #expect(resolved.frames[w2] == slots(.bsp, context)[w2])
    }

    @Test("A traveler is never plated")
    func travelerIsNotPlated() {
        var context = context(bounds: [w2: floor(900)])
        context.travelers = [w2]
        #expect(resolve(.bsp, context).plates.isEmpty)
    }

    @Test("A window a run parks keeps its park, no plate")
    func runParkedIsNotPlated() {
        let context = context(bounds: [w2: floor(900)])
        #expect(resolve(.bsp, context, parked: [w2]).plates.isEmpty)
    }
}
