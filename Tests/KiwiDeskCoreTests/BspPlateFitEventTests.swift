import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The plate fit's event doors (#3822), through the real handler:
/// a new window's arrival, a close, a minimize, a hide and the
/// returns from the last two fit; a Desktop reveal and a re-track
/// do not. Space 1 is BSP on a pinned 1200×800 display with
/// `min_window_size` 300; window 2's app refuses below 700 pt wide,
/// so beside window 3 in the right column it is plated, and alone
/// beside window 1 a split can lend it the room. Skips without a
/// screen, since the fit lays the Space out on one.
@Suite("BSP plate fit: events (#3822)", .serialized)
@MainActor
struct BspPlateFitEventTests {
    private let one = SpaceID("1")
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let w3 = WindowID(3)

    private func makeCore(_ ids: [UInt32]) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-fit-ev-\(UUID().uuidString)")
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
        teachWideFloor(core)
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: 1, appName: "A")
    }

    /// A corroborated 700 pt minimum width on window 2: two
    /// distinct asks, each refused at 700 twice.
    private func teachWideFloor(_ core: KiwiCore) {
        for asked in [CGFloat(600), 550] {
            for _ in 0..<2 {
                core.tiler.boundLearner.recordAsk(
                    w2,
                    size: CGSize(width: asked, height: 380)
                )
                core.tiler.boundLearner.observe(
                    w2,
                    currentSize: CGSize(width: 700, height: 380),
                    settledRead: true
                )
            }
        }
        #expect(core.tiler.sizeBound(for: w2)?.minWidth == 700)
    }

    /// The windows Space 1's layout plates now.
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

    /// Windows 1–3, window 2 plated in the right column.
    private func trio() -> KiwiCore {
        let core = makeCore([1, 2, 3])
        #expect(plated(core) == [w2])
        return core
    }

    @Test("a new window's arrival fits")
    func createdArrivalFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1])
        core.windowCreates.isLive = true
        core.windowCreates.noteCreated(w2, at: core.wallClock())
        core.handle(.windowCreated(window(2)))
        #expect(plated(core).isEmpty)
    }

    @Test("a Desktop reveal fits nothing")
    func revealDoesNotFit() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2])
        // Window 2 left with its Desktop: departed, no mark.
        core.state.apply(.windowDestroyed(w2, wasMinimized: false))
        core.windowCreates.isLive = true
        core.handle(.windowCreated(window(2)))
        #expect(plated(core) == [w2])
    }

    @Test("a window shown again after a close fits as an open")
    func closeReturnFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2])
        // Window 2 closed: the gone handler's mark, then its return.
        core.state.apply(.windowDestroyed(w2, wasMinimized: false))
        core.state.closedDepartures.insert(w2)
        core.windowCreates.isLive = true
        core.handle(.windowCreated(window(2)))
        #expect(plated(core).isEmpty)
    }

    @Test("a re-track with no create route fits nothing")
    func unreportedDoesNotFit() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1])
        core.windowCreates.isLive = false
        core.handle(.windowCreated(window(2)))
        #expect(plated(core) == [w2])
    }

    @Test("a close fits")
    func closeFits() {
        guard NSScreen.main != nil else { return }
        let core = trio()
        core.handle(.windowDestroyed(w3, wasMinimized: false))
        #expect(plated(core).isEmpty)
    }

    @Test("a minimize fits")
    func minimizeFits() {
        guard NSScreen.main != nil else { return }
        let core = trio()
        core.handle(.windowDestroyed(w3, wasMinimized: true))
        #expect(plated(core).isEmpty)
    }

    @Test("a hide fits")
    func hideFits() {
        guard NSScreen.main != nil else { return }
        let core = trio()
        core.handle(.windowHidden(w3))
        #expect(plated(core).isEmpty)
    }

    @Test("a return from a minimize fits")
    func unminimizeFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2])
        core.state.apply(.windowDestroyed(w2, wasMinimized: true))
        core.windowCreates.isLive = true
        core.handle(.windowCreated(window(2)))
        #expect(plated(core).isEmpty)
    }

    @Test("a return from a hide fits, and spends its mark")
    func unhideFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2])
        core.state.apply(.windowHidden(w2))
        #expect(core.state.hiddenDepartures.contains(w2))
        core.windowCreates.isLive = true
        core.handle(.windowCreated(window(2)))
        #expect(plated(core).isEmpty)
        #expect(!core.state.hiddenDepartures.contains(w2))
    }

    @Test("a float's close fits nothing")
    func floatCloseDoesNotFit() {
        guard NSScreen.main != nil else { return }
        let core = trio()
        core.state.setFloating(w3, true)
        // Unfitted: window 1 beside 2 alone, still plated.
        #expect(plated(core) == [w2])
        core.handle(.windowDestroyed(w3, wasMinimized: false))
        #expect(plated(core) == [w2])
    }

    @Test("a hide's mark follows a re-key")
    func hideMarkFollowsRekey() {
        let core = makeCore([1, 2])
        core.state.apply(.windowHidden(w2))
        core.state.rekey(w2, to: WindowID(9))
        #expect(!core.state.hiddenDepartures.contains(w2))
        #expect(core.state.hiddenDepartures.contains(WindowID(9)))
    }

    @Test("the arrangement reset forgets the hide mark")
    func resetForgetsTheHideMark() {
        let core = makeCore([1, 2])
        core.state.apply(.windowHidden(w2))
        #expect(core.state.hiddenDepartures.contains(w2))
        core.state.forgetRememberedSpaces()
        #expect(core.state.hiddenDepartures.isEmpty)
    }

    @Test("leaving full screen fits")
    func fullscreenExitFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2])
        #expect(plated(core) == [w2])
        core.state.apply(.windowFullscreenChanged(w2, isFullscreen: true))
        core.handle(.windowFullscreenChanged(w2, isFullscreen: false))
        #expect(plated(core).isEmpty)
    }

    @Test("a reconcile's float flip fits, either way")
    func floatFlipFits() {
        guard NSScreen.main != nil else { return }
        let core = trio()
        core.handle(.windowFloatChanged(w3, isFloating: true))
        #expect(plated(core).isEmpty)
        let back = makeCore([1, 2])
        back.state.apply(.windowFloatChanged(w2, isFloating: true))
        back.handle(.windowFloatChanged(w2, isFloating: false))
        #expect(plated(back).isEmpty)
    }

    @Test("an app's exit fits")
    func appExitFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore([1, 2])
        let other = ManagedWindow(id: w3, pid: 2, appName: "B")
        core.state.apply(.windowCreated(other))
        #expect(plated(core) == [w2])
        core.handle(.appTerminated(pid: 2))
        #expect(plated(core).isEmpty)
    }

    @Test("a Space not placed as BSP fits nothing")
    func otherLayoutFitsNothing() {
        guard NSScreen.main != nil else { return }
        let core = trio()
        core.state.workspaces.withSpace(one) { $0.mode = .stack }
        core.handle(.windowDestroyed(w3, wasMinimized: false))
        #expect(core.sessionRatios(of: one).bspSplits == nil)
    }

    @Test("a hidden window's destroy spends its mark")
    func destroySpendsTheHideMark() {
        let core = makeCore([1, 2])
        core.state.apply(.windowHidden(w2))
        #expect(core.state.hiddenDepartures.contains(w2))
        core.state.apply(.windowDestroyed(w2, wasMinimized: false))
        #expect(!core.state.hiddenDepartures.contains(w2))
    }
}
