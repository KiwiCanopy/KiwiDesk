import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// An id swap trades a float's frame for a tiled window's slot
/// (#2887): the float tiles at the slot, the tiled window floats
/// at the float's frame, in one Space and across Spaces. The
/// refusals are `SwapFloatTradeRefusalTests`'.
@Suite("swap trades a float with a tiled window (#2887)", .serialized)
@MainActor
struct SwapFloatTradeTests {
    static let one = SpaceID("1")
    static let two = SpaceID("2")
    /// Where float 3 sits on Space 1, and float 6's capture on
    /// the unshown Space 2: inside the pinned screen.
    static let floatFrame = CGRect(x: 200, y: 150, width: 500, height: 400)
    static let parkedFrame = CGRect(x: 300, y: 200, width: 420, height: 380)

    /// Space 1 (shown): tiled 1, 2 (focused), float 3. Space 2:
    /// tiled 4, 5 and float 6, parked with a capture. Animation is
    /// off, so a write lands on `frames` at once.
    static func makeCore(
        frames: @escaping @MainActor (WindowID, CGRect) -> Void = {
            _,
            _ in
        }
    ) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-float-trade-\(UUID().uuidString)"
                )
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1600, height: 975)
        }
        core.tiler.animation.isEnabled = false
        core.tiler.animation.apply = { id, frame, _ in frames(id, frame) }
        for raw in [UInt32(1), 2] {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(raw),
                        pid: 900_001,
                        appName: "A"
                    )
                )
            )
        }
        file(core, 3, in: one, frame: floatFrame, floating: true)
        file(core, 4, in: two)
        file(core, 5, in: two)
        file(core, 6, in: two, frame: .zero, floating: true)
        // Placed before the capture, so no later pass reads Space 2
        // as shown and delivers it.
        core.retile()
        #expect(!core.state.workspaces.visibleSpaces.contains(two))
        core.tiler.seedStash(WindowID(6), frame: parkedFrame)
        core.state.workspaces.focus(WindowID(2), in: one)
        #expect(core.focusedWindowID == WindowID(2))
        return core
    }

    static func file(
        _ core: KiwiCore,
        _ raw: UInt32,
        in space: SpaceID,
        frame: CGRect = .zero,
        floating: Bool = false
    ) {
        core.state.windows.upsert(
            ManagedWindow(
                id: WindowID(raw),
                pid: 900_002,
                appName: "B",
                frame: frame
            )
        )
        core.state.workspaces.add(WindowID(raw), to: space)
        if floating { core.state.setFloating(WindowID(raw), true) }
    }

    private func row(_ core: KiwiCore, _ space: SpaceID) -> [UInt32] {
        core.state.workspaces[space]?.windows.map(\.raw) ?? []
    }

    private func floats(_ core: KiwiCore, _ raw: UInt32) -> Bool {
        core.state.windows[WindowID(raw)]?.isFloating == true
    }

    @Test("in one Space the float takes the slot, its break and weight")
    func sameSpaceTakesTheSlot() {
        let core = Self.makeCore()
        core.state.workspaces.withSpace(Self.one) {
            $0.trackBreaks.insert(WindowID(2))
            $0.trackWeights[WindowID(2)] = 1.5
        }
        #expect(core.execute("swap", args: [.number(3)]).isSuccess)
        #expect(row(core, Self.one) == [1, 3, 2])
        let space = core.state.workspaces[Self.one]
        #expect(space?.trackBreaks.contains(WindowID(3)) == true)
        #expect(space?.trackWeights[WindowID(3)] == 1.5)
        #expect(core.focusedWindowID == WindowID(2))
    }

    @Test("the user float moves from the float to the tiled window")
    func userFloatMoves() {
        let core = Self.makeCore()
        #expect(core.execute("swap", args: [.number(3)]).isSuccess)
        #expect(!floats(core, 3))
        #expect(floats(core, 2))
        #expect(!core.state.userFloated.contains(WindowID(3)))
        #expect(core.state.userFloated.contains(WindowID(2)))
    }

    @Test("the tiling window files its frame, the floating one none")
    func floatFramesFollow() {
        let core = Self.makeCore()
        core.state.floatFrames[WindowID(2)] = .init(
            pid: 900_001,
            frame: CGRect(x: 0, y: 0, width: 10, height: 10)
        )
        #expect(core.execute("swap", args: [.number(3)]).isSuccess)
        #expect(core.state.floatFrames[WindowID(3)]?.frame == Self.floatFrame)
        #expect(core.state.floatFrames[WindowID(2)] == nil)
    }

    @Test(
        "the new float lands at the float's frame",
        arguments: [FloatPlacement.center, .keep]
    )
    func placedAtTheFrame(mode: FloatPlacement) {
        var frames: [WindowID: CGRect] = [:]
        let core = Self.makeCore { frames[$0] = $1 }
        core.tiler.settings.floatPlacement = mode
        #expect(core.execute("swap", args: [.number(3)]).isSuccess)
        #expect(frames[WindowID(2)] == Self.floatFrame)
    }

    /// A maximized float hands over the frame its Maximize returns
    /// to, the one `make_tiled` files (#3036), never the fill.
    @Test("a maximized float hands over its return frame")
    func maximizedHandsTheReturn() {
        var frames: [WindowID: CGRect] = [:]
        let core = Self.makeCore { frames[$0] = $1 }
        let back = CGRect(x: 400, y: 300, width: 450, height: 350)
        core.state.maximizedFloatReturn[WindowID(3)] = .init(
            pid: 900_002,
            frame: back
        )
        // A capture beside it never outranks the return.
        core.tiler.seedStash(WindowID(3), frame: Self.parkedFrame)
        #expect(core.execute("swap", args: [.number(3)]).isSuccess)
        #expect(frames[WindowID(2)] == back)
        #expect(core.state.floatFrames[WindowID(3)]?.frame == back)
    }

    @Test("a parked Space seeds the capture's frame and writes nothing")
    func parkedSpaceSeeds() {
        var frames: [WindowID: CGRect] = [:]
        let core = Self.makeCore { frames[$0] = $1 }
        let response = core.execute(
            "swap",
            args: [.number(4), .number(6)]
        )
        #expect(response.isSuccess)
        #expect(row(core, Self.two) == [6, 5, 4])
        #expect(core.tiler.stashOriginal(WindowID(4)) == Self.parkedFrame)
        #expect(frames[WindowID(4)] == nil)
        // The capture, never the parked window's own frame.
        #expect(core.state.floatFrames[WindowID(6)]?.frame == Self.parkedFrame)
    }

    @Test("across Spaces the new float lands at the frame as it stands")
    func acrossSpacesLandsAtTheFrame() {
        var frames: [WindowID: CGRect] = [:]
        let core = Self.makeCore { frames[$0] = $1 }
        let response = core.execute(
            "swap",
            args: [.number(3), .number(4)]
        )
        #expect(response.isSuccess)
        #expect(core.state.workspaces.space(of: WindowID(3)) == Self.two)
        #expect(core.state.workspaces.space(of: WindowID(4)) == Self.one)
        #expect(!floats(core, 3))
        #expect(floats(core, 4))
        #expect(frames[WindowID(4)] == Self.floatFrame)
    }

    /// A window arriving from a parked Space still reads its corner;
    /// a write would leave the stranded-float net to re-centre it,
    /// so the restore delivers the frame (device, 2026-11-30).
    @Test("a parked arrival is seeded, never written over its corner")
    func parkedArrivalIsSeeded() throws {
        var frames: [WindowID: CGRect] = [:]
        let core = Self.makeCore { frames[$0] = $1 }
        // The park's own screen seam, pinned (#878).
        let screen = CGRect(x: 0, y: 0, width: 1600, height: 1000)
        core.tiler.allScreenBounds = { [screen] }
        let corner = TilingEngine.stashFrame(
            CGRect(x: 0, y: 0, width: 600, height: 400),
            in: screen,
            corner: .bottomRight
        )
        try #require(core.tiler.looksStashed(corner))
        core.state.apply(.windowResized(WindowID(4), corner))
        frames = [:]
        let response = core.execute(
            "swap",
            args: [.number(3), .number(4)]
        )
        #expect(response.isSuccess)
        #expect(frames[WindowID(4)] == nil)
        // Seeded, then sent by the trade's own pass.
        let sent =
            core.tiler.stashOriginal(WindowID(4))
            ?? core.tiler.recentInstantTarget(WindowID(4))
        #expect(sent == Self.floatFrame)
    }

    @Test("a floating Space's member trades with no flag written")
    func floatingSpaceTradesPlaces() {
        let core = Self.makeCore()
        core.state.workspaces.ensureSpace(SpaceID("3"))
        core.state.workspaces.setMode(SpaceID("3"), .floating)
        Self.file(core, 7, in: SpaceID("3"), frame: Self.floatFrame)
        let response = core.execute(
            "swap",
            args: [.number(7), .number(1)]
        )
        #expect(response.isSuccess)
        #expect(core.state.workspaces.space(of: WindowID(1)) == SpaceID("3"))
        #expect(!floats(core, 1))
        #expect(!floats(core, 7))
        #expect(!core.state.userFloated.contains(WindowID(1)))
        // Space 3 is unshown: the frame is seeded for its visit.
        #expect(core.tiler.stashOriginal(WindowID(1)) == Self.floatFrame)
    }

    /// Focus follows your window into the float's parked Space,
    /// which the switch shows: it lands at the capture's frame.
    @Test("a follow lands your window at the parked float's frame")
    func followLandsAtTheFrame() {
        var frames: [WindowID: CGRect] = [:]
        let core = Self.makeCore { frames[$0] = $1 }
        // The fixture's own pass laid 2 out in its slot.
        frames = [:]
        #expect(core.execute("swap", args: [.number(6)]).isSuccess)
        #expect(core.state.workspaces.activeSpace == Self.two)
        #expect(core.focusedWindowID == WindowID(2))
        #expect(floats(core, 2))
        #expect(!floats(core, 6))
        #expect(row(core, Self.one) == [1, 6, 3])
        // The switch's pass delivers the capture as one instant set.
        #expect(
            core.tiler.recentInstantTarget(WindowID(2)) == Self.parkedFrame
        )
        #expect(frames[WindowID(2)] == nil)
    }
}
