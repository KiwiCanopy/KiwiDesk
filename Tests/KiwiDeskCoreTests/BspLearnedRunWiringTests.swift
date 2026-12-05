import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// BSP's learned overflow over a real core (#3794): a row the
/// learned floors cannot fit scrolls instead of ending in the
/// heal's unfit pill, a forced pass draws the same run, and a
/// visiting traveler's floor cuts nothing. The layout's walk is
/// `BspLearnedRunTests`. Display and `min_window_size` pinned
/// (#531, #660).
@Suite("BSP learned run wiring (#3794)", .serialized)
@MainActor
struct BspLearnedRunWiringTests {
    /// `count` windows in alternating bsp on a pinned 1800×1000
    /// display, wide enough that the count overflow (#2542) never
    /// runs for four: only a learned floor can cut.
    private func makeCore(count: Int = 4) -> (KiwiCore, SpaceID) {
        let directory =
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwidesk-bsp-learned-\(UUID().uuidString)"
            )
        let core = makeTestCore(configDirectory: directory)
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1800, height: 1000)
        }
        #expect(core.tiler.settings.minWindowSizes == MinWindowSizes(all: 300))
        for id in 1...count {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(id)),
                        pid: pid_t(id),
                        appName: "App\(id)"
                    )
                )
            )
        }
        let space = core.state.workspaces.space(of: WindowID(1))!
        core.execute(
            "set_mode",
            args: [.string(space.raw), .string("bsp")]
        )
        core.execute("bsp.set_strategy", args: [.string("alternating")])
        #expect(zone(core, space) == nil)
        core.state.workspaces.focus(WindowID(1), in: space)
        return (core, space)
    }

    /// Teaches a corroborated minimum width: two distinct asks,
    /// each refused twice with the same answer.
    private func seed(_ core: KiwiCore, _ window: UInt32, width: CGFloat) {
        let id = WindowID(window)
        for step in [CGFloat(60), CGFloat(110)] {
            for _ in 0..<2 {
                core.tiler.boundLearner.recordAsk(
                    id,
                    size: CGSize(width: width - step, height: 385)
                )
                core.tiler.boundLearner.observe(
                    id,
                    currentSize: CGSize(width: width, height: 385),
                    settledRead: true
                )
            }
        }
        #expect(core.tiler.sizeBound(for: id)?.minWidth == width)
    }

    private func zone(_ core: KiwiCore, _ space: SpaceID) -> RunZone? {
        let input = core.tiler.layoutInput(
            state: core.state,
            space: core.state.workspaces[space]!,
            screen: NSScreen.main!
        )
        return BspLayout.zones(for: input.tiled, in: input.context)?.first
    }

    /// w1 1000 wide beside w2 over (w3 | w4 574): the row
    /// 1000 + 300 + 574 cannot fit, the run of w2…w4 can.
    private func seedDeviceShape(_ core: KiwiCore) {
        seed(core, 1, width: 1000)
        seed(core, 4, width: 574)
    }

    @Test("An unfittable row scrolls instead of cueing unfit")
    func unfitRowScrolls() throws {
        guard NSScreen.main != nil else { return }
        let (core, space) = makeCore()
        seedDeviceShape(core)
        var refusals: [ResizeRefusal] = []
        core.borders.onResizeRefusal = { refusals.append($0) }
        var log: [String] = []
        core.onLog = { log.append($0) }
        core.retile()
        let run = try #require(zone(core, space))
        #expect(run.members == [2, 3, 4].map { WindowID($0) })
        #expect(!run.vertical)
        #expect(!log.contains { $0.contains("split floor unfit") })
        #expect(refusals.isEmpty)
        // The heal gave w1 its floor beside the run.
        let frame = try #require(
            core.tiler.calculatedFrames(state: core.state)[WindowID(1)]
        )
        #expect(frame.width >= 1000)
    }

    @Test("A forced pass draws the same run")
    func forcedPassKeepsTheRun() throws {
        guard NSScreen.main != nil else { return }
        let (core, space) = makeCore()
        seedDeviceShape(core)
        core.retile()
        let normal = try #require(zone(core, space))
        var log: [String] = []
        core.onLog = { log.append($0) }
        core.retile(pass: .apply)
        #expect(!log.contains { $0.contains("split floor unfit") })
        var forced: RunZone?
        core.tiler.withForcedPass(true) { forced = zone(core, space) }
        #expect(forced == normal)
    }

    @Test("A press along a one-window page divides nothing")
    func pressAlongThePageRefuses() throws {
        guard NSScreen.main != nil else { return }
        let (core, space) = makeCore()
        seedDeviceShape(core)
        core.retile()
        core.state.workspaces.focus(WindowID(2), in: space)
        var refusals: [ResizeRefusal] = []
        core.borders.onResizeRefusal = { refusals.append($0) }
        let reply = core.execute(
            "resize",
            args: [.string("x"), .number(40)]
        )
        #expect(reply.error == "the run shows one window a page")
        #expect(
            refusals.contains {
                if case .nothingToDivide(WindowID(2), _) = $0 {
                    return true
                }
                return false
            }
        )
        let after = try #require(core.state.workspaces[space])
        #expect(after.runSizes.isEmpty)
        #expect(after.stackWeights.isEmpty)
    }

    @Test("A local window's floor past the row cuts a run")
    func localFloorCuts() {
        guard NSScreen.main != nil else { return }
        let (core, space) = makeCore()
        // w1 at 1500 leaves the rest no room for w2…w4.
        seed(core, 1, width: 1500)
        core.retile()
        #expect(zone(core, space) != nil)
    }

    @Test("A visiting traveler's floor cuts no run")
    func travelerCutsNothing() {
        guard NSScreen.main != nil else { return }
        let (core, space) = makeCore(count: 3)
        // A tiled-sticky window homed on ANOTHER space, drawn
        // first, where `localFloorCuts`' w1 sits.
        core.state.windows.upsert(
            ManagedWindow(
                id: WindowID(9),
                pid: 9,
                appName: "Visitor",
                stickyScope: .global
            )
        )
        core.state.workspaces.add(WindowID(9), to: SpaceID("2"))
        let s1 = core.state.workspaces[space]!
        #expect(
            core.state.effectiveTiledMembers(of: s1)
                == [9, 1, 2, 3].map { WindowID($0) }
        )
        seed(core, 9, width: 1500)
        core.retile()
        #expect(zone(core, space) == nil)
    }
}
