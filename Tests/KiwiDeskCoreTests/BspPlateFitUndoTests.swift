import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Layout undo across a plate fit (#3822): the open or close the
/// fit rides rebases the history as #3601 does, and the fit's split
/// is carried onto the top step's sizing, so undo still reads the
/// live arrangement as recorded and the Space's history survives.
/// Space 1 BSP on a pinned 1200×800 display, `min_window_size`
/// 300. Skips without a screen.
@Suite("BSP plate fit: layout undo (#3822)", .serialized)
@MainActor
struct BspPlateFitUndoTests {
    private let one = SpaceID("1")
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let w3 = WindowID(3)

    private func makeCore(_ ids: [UInt32]) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-fit-undo-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        #expect(
            core.tiler.settings.minWindowSizes == MinWindowSizes(all: 300)
        )
        core.state.workspaces.ensureSpace(one)
        for id in ids { core.state.apply(.windowCreated(window(id))) }
        core.state.workspaces.focus(w1, in: one)
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: 1, appName: "A")
    }

    /// A corroborated minimum on `id`: two distinct asks on `axis`
    /// ("x" width, "y" height), each refused at `floor` twice.
    private func teach(
        _ core: KiwiCore,
        _ id: WindowID,
        axis: String,
        floor: CGFloat,
        asks: [CGFloat]
    ) {
        for asked in asks {
            for _ in 0..<2 {
                let ask =
                    axis == "x"
                    ? CGSize(width: asked, height: 380)
                    : CGSize(width: 580, height: asked)
                let answer =
                    axis == "x"
                    ? CGSize(width: floor, height: 380)
                    : CGSize(width: 580, height: floor)
                core.tiler.boundLearner.recordAsk(id, size: ask)
                core.tiler.boundLearner.observe(
                    id,
                    currentSize: answer,
                    settledRead: true
                )
            }
        }
    }

    private func plated(_ core: KiwiCore) -> Set<WindowID> {
        guard let space = core.state.workspaces[one],
            let screen = TilingEngine.screen(for: one, in: core.state)
        else { return [] }
        let input = core.tiler.layoutInput(
            state: core.state,
            space: space,
            screen: screen
        )
        let slots = LayoutEngine.calculate(
            mode: .bsp,
            windows: input.tiled,
            context: input.context
        )
        return Set(
            CellPlates.cells(
                slots: slots,
                windows: input.tiled,
                parked: [],
                context: input.context
            ).keys
        )
    }

    private func order(_ core: KiwiCore) -> [UInt32] {
        core.state.workspaces[one]?.windows.map(\.raw) ?? []
    }

    @Test("swap, a close that fits, undo: the swap comes back")
    func closeFitKeepsHistory() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2, 3])
        // Window 2 needs 700 pt: plated on the left beside 1 and 3.
        teach(core, w2, axis: "x", floor: 700, asks: [600, 550])
        #expect(core.execute("swap", args: [.string("right")]).isSuccess)
        #expect(order(core) == [2, 1, 3])
        #expect(plated(core) == [w2])
        core.handle(.windowDestroyed(w3, wasMinimized: false))
        #expect(plated(core).isEmpty)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2])
    }

    @Test("swap, an arrival that fits, undo: the swap comes back")
    func arrivalFitKeepsHistory() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 3])
        // Window 2 needs 420 pt of a 740 pt column, leaving 1 its 300.
        teach(core, w2, axis: "y", floor: 420, asks: [380, 330])
        #expect(core.execute("swap", args: [.string("right")]).isSuccess)
        #expect(order(core) == [3, 1])
        core.windowCreates.isLive = true
        core.windowCreates.noteCreated(w2, at: core.wallClock())
        core.handle(.windowCreated(window(2)))
        #expect(order(core) == [3, 1, 2])
        #expect(plated(core).isEmpty)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2, 3])
    }

    @Test("swap, a hide that fits, undo: the swap comes back")
    func hideFitKeepsHistory() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2, 3])
        teach(core, w2, axis: "x", floor: 700, asks: [600, 550])
        #expect(core.execute("swap", args: [.string("right")]).isSuccess)
        #expect(plated(core) == [w2])
        // A hide leaves every step, as a close does (#3882).
        core.handle(.windowHidden(w3))
        #expect(plated(core).isEmpty)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2])
        core.handle(.windowCreated(window(3)))
        #expect(order(core) == [1, 2, 3])
        #expect(core.execute("redo_layout").isSuccess)
        #expect(order(core) == [2, 1, 3])
    }

    @Test("undo, a close that fits, redo: the swap goes again")
    func closeFitKeepsRedo() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2, 3])
        teach(core, w2, axis: "x", floor: 700, asks: [600, 550])
        #expect(core.execute("swap", args: [.string("right")]).isSuccess)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2, 3])
        // Window 2 beside 1 and 3 on the right: plated, then fitted.
        #expect(plated(core) == [w2])
        core.handle(.windowDestroyed(w3, wasMinimized: false))
        #expect(plated(core).isEmpty)
        #expect(core.execute("redo_layout").isSuccess)
        #expect(order(core) == [2, 1])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2])
    }

    @Test("swap, a full-screen exit that fits, undo: the swap comes back")
    func fullscreenExitFitKeepsHistory() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2, 3])
        // Window 3 needs 420 pt of a 740 pt column, leaving 1 its 300.
        teach(core, w3, axis: "y", floor: 420, asks: [380, 330])
        core.state.apply(.windowFullscreenChanged(w3, isFullscreen: true))
        #expect(core.execute("swap", args: [.string("right")]).isSuccess)
        #expect(order(core) == [2, 1, 3])
        core.handle(.windowFullscreenChanged(w3, isFullscreen: false))
        #expect(plated(core).isEmpty)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2, 3])
    }
}
