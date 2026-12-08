import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The plate fit's act doors (#3822), through the real commands:
/// a Float, a pocketing mark and a move between Spaces fit; a swap,
/// a cross-Space trade, a take-out (a float joining) and a profile
/// apply do not. The fixture is `BspPlateFitEventTests`': Space 1
/// BSP on a pinned 1200×800 display, `min_window_size` 300, and
/// window 2's app refusing below 700 pt wide, plated beside window
/// 3 in the right column. Skips without a screen.
@Suite("BSP plate fit: acts (#3822)", .serialized)
@MainActor
struct BspPlateFitActTests {
    private let one = SpaceID("1")
    private let two = SpaceID("2")
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let w3 = WindowID(3)

    /// Windows 1–3 in Space 1, window 3 focused, window 2 plated.
    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-fit-act-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        #expect(
            core.tiler.settings.minWindowSizes == MinWindowSizes(all: 300)
        )
        core.state.workspaces.ensureSpace(one)
        for id: UInt32 in 1...3 {
            core.state.apply(.windowCreated(window(id)))
        }
        core.state.workspaces.focus(w3, in: one)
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
        #expect(plated(core) == [w2])
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: 1, appName: "A")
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

    /// Whether Space 1 holds a session BSP split.
    private func hasSplits(_ core: KiwiCore) -> Bool {
        core.sessionRatios(of: one).bspSplits != nil
    }

    @Test("a Float fits the Space it leaves")
    func floatFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        #expect(core.execute("toggle_floating").isSuccess)
        #expect(plated(core).isEmpty)
    }

    @Test("a Tile back fits too")
    func tileFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        core.state.setFloating(w3, true)
        core.state.setFloating(w1, true)
        // Window 2 tiles alone; a Tile of 1 brings back a pair.
        #expect(plated(core).isEmpty)
        core.state.workspaces.focus(w1, in: one)
        #expect(core.execute("toggle_floating").isSuccess)
        #expect(plated(core).isEmpty)
        #expect(hasSplits(core))
    }

    @Test("pocketing a tiled window fits")
    func pocketPutInFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        #expect(core.execute("pocket").isSuccess)
        #expect(core.state.isPocketed(w3))
        #expect(plated(core).isEmpty)
    }

    @Test("a take-out tiles nothing and fits nothing")
    func pocketTakeOutDoesNotFit() {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        core.state.markPocketWindow(w3)
        core.state.pocketWindow(w3)
        #expect(plated(core) == [w2])
        #expect(core.takePocketOut(w3))
        #expect(plated(core) == [w2])
        #expect(!hasSplits(core))
    }

    @Test("a move to another Space fits the Space left")
    func moveFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        #expect(
            core.execute("move_to_space", args: [.string("2")]).isSuccess
        )
        #expect(core.state.workspaces.space(of: w3) == two)
        #expect(plated(core).isEmpty)
    }

    @Test("a swap fits nothing")
    func swapDoesNotFit() {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        #expect(core.execute("swap", args: [.string("up")]).isSuccess)
        #expect(core.state.workspaces[one]?.windows == [w1, w3, w2])
        #expect(plated(core) == [w2])
        #expect(!hasSplits(core))
    }

    @Test("a cross-Space trade fits nothing")
    func tradeDoesNotFit() {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        core.state.workspaces.ensureSpace(two)
        core.state.apply(.windowCreated(window(4)))
        core.state.workspaces.remove(WindowID(4))
        core.state.workspaces.add(WindowID(4), to: two)
        core.state.workspaces.focus(w3, in: one)
        core.moveWindow(
            w3,
            to: two,
            follow: false,
            trading: WindowID(4),
            origin: .act(in: nil)
        )
        #expect(core.state.workspaces.space(of: WindowID(4)) == one)
        #expect(plated(core) == [w2])
        #expect(!hasSplits(core))
    }

    @Test("a profile apply fits nothing")
    func profileApplyDoesNotFit() throws {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        let profile = Profile(
            name: "Fit",
            monitorSets: [],
            spaces: [one],
            spaceModes: [one: .bsp],
            settings: core.tiler.settings
        )
        try core.profiles.write(profile)
        core.apply(profile: profile, cause: .event)
        #expect(plated(core) == [w2])
        #expect(!hasSplits(core))
    }

    @Test("marking a pocket window fits")
    func pocketMarkFits() {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        core.markAsPocketWindow(w3)
        #expect(plated(core).isEmpty)
    }

    @Test("a restore's filing fits nothing")
    func restoreFilingDoesNotFit() {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        core.state.workspaces.ensureSpace(two)
        core.fileMembership(w3, into: two, from: one, restoring: true)
        #expect(plated(core) == [w2])
        #expect(!hasSplits(core))
    }
}
