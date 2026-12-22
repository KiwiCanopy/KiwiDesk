import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// #674, the close path: the close-return pick can cross several
/// scrolling slots, and `focusWindow`'s own jump arm cannot see
/// it — the destroy fold already wrote the pick into
/// `space.focused`, so the anchor the jump test reads IS the
/// target. `armCloseReturnRestack` re-derives the distance from
/// the removed slot; this suite proves the arm directly rather
/// than through a driven destroy, whose raise needs a live AX
/// element a fabricated pid never has. The fold's
/// `tiledSlot` fact is `CloseFocusReturnTests`' half.
///
/// Companion to `ZOrderFocusJumpTests`, split per the
/// early-split convention. Same suite shape: `.enabled(if:)` so
/// a screenless runner reports SKIP, `.serialized` for the
/// shared animation engine the dummy pan holds mid-flight.
@Suite(
    "Z-order restore on close-return jumps (#674)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct ZOrderCloseReturnArmTests {

    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-close-arm-\(UUID().uuidString)"
                )
        )
        // Pin the display the overflow verdict is read from
        // (tests.md / #531).
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 875)
        }
        return core
    }

    /// `count` windows in one scrolling space, focus on `focused`.
    private func makeSpace(
        _ core: KiwiCore,
        windows count: Int,
        focused: UInt32
    ) -> SpaceID {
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
        _ = core.execute(
            "set_mode",
            args: [.string(space.raw), .string("scrolling")]
        )
        core.state.workspaces.focus(WindowID(focused), in: space)
        return space
    }

    /// Holds the animation engine mid-flight so a scheduled
    /// restore stays pending instead of firing at once.
    private func startDummyPan(_ core: KiwiCore) -> Bool {
        guard let screen = NSScreen.screens.first else { return false }
        core.tiler.animation.animate(
            window: WindowID(999),
            on: screen,
            from: CGRect(x: 0, y: 0, width: 100, height: 100),
            to: CGRect(x: 800, y: 0, width: 100, height: 100)
        )
        return core.tiler.animation.activeCount > 0
    }

    @Test("A multi-slot close-return arms a restore")
    func closeReturnJumpArmsRestore() throws {
        let core = makeCore()
        // Six auto-width slots overflow 1440 pt. The closed
        // window sat at tiled slot 4; the close-return pick is
        // window 1 (slot 0) — a four-slot jump.
        _ = makeSpace(core, windows: 6, focused: 1)
        try #require(startDummyPan(core))
        #expect(!core.pendingZOrderRestore)
        core.armCloseReturnRestack(
            to: WindowID(1),
            fromRemovedSlot: 4
        )
        #expect(core.pendingZOrderRestore)
        core.tiler.animation.cancelAll(snapToTargets: false)
        #expect(!core.pendingZOrderRestore)
    }

    @Test("A distance-2 pick — the minimal jump — arms")
    func minimalJumpArms() throws {
        let core = makeCore()
        // The boundary pin for the `> 1` threshold: distance 2
        // is the smallest jump that must arm, so a widened
        // trigger (`> 2`) reds here and nowhere else.
        _ = makeSpace(core, windows: 6, focused: 4)
        try #require(startDummyPan(core))
        core.armCloseReturnRestack(
            to: WindowID(4),
            fromRemovedSlot: 1
        )
        #expect(core.pendingZOrderRestore)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    /// The successor pick is a ±1 move, but the close brings the
    /// next window into view, whose order a restore no longer keeps
    /// (#2985): the wrong pile member would stay on top. Vertical,
    /// since macOS walls the top on every host and a pile needs a
    /// wall; a side edge's wall is the host's screens. Three 300 pt
    /// slots fit, so the third lands over the top pile's window.
    @Test("An adjacent pick arms when another window shows")
    func adjacentPickArmsWhenAnotherShows() throws {
        let core = makeCore()
        _ = makeSpace(core, windows: 6, focused: 6)
        #expect(
            core.execute(
                "scroll.set_orientation",
                args: [.string("vertical")]
            ).isSuccess
        )
        #expect(
            core.execute(
                "scroll.set_slot_size",
                args: [.number(300)]
            ).isSuccess
        )
        try #require(startDummyPan(core))
        core.armCloseReturnRestack(
            to: WindowID(6),
            fromRemovedSlot: 5
        )
        #expect(core.pendingZOrderRestore)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    /// An overflowing row whose slots show nothing past the focus but
    /// slivers: the pick brought nothing into view worth a restore.
    @Test("An adjacent pick showing only slivers arms nothing")
    func adjacentPickShowingSliversArmsNothing() throws {
        let core = makeCore()
        _ = makeSpace(core, windows: 6, focused: 3)
        try #require(startDummyPan(core))
        core.armCloseReturnRestack(
            to: WindowID(3),
            fromRemovedSlot: 2
        )
        #expect(!core.pendingZOrderRestore)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    /// A row that fits has no pile for a restore to order.
    @Test("An adjacent pick in a row that fits arms nothing")
    func adjacentPickInFittingRowArmsNothing() throws {
        let core = makeCore()
        _ = makeSpace(core, windows: 3, focused: 2)
        #expect(
            core.execute(
                "scroll.set_slot_size",
                args: [.number(200)]
            ).isSuccess
        )
        try #require(startDummyPan(core))
        core.armCloseReturnRestack(
            to: WindowID(2),
            fromRemovedSlot: 1
        )
        #expect(!core.pendingZOrderRestore)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    @Test("A nil removed slot arms nothing")
    func nilSlotArmsNothing() throws {
        let core = makeCore()
        // A closed float or fullscreen member has no tiled slot:
        // no evidence of a jump, same asymmetry as
        // `scrollFocusJumpsSlots` — a spurious restack costs N
        // blocking raises and buries the float layer. The target
        // sits at the far end (slot 5), so a mutation that
        // defaults a nil slot to 0 would read a jump here.
        _ = makeSpace(core, windows: 6, focused: 6)
        try #require(startDummyPan(core))
        core.armCloseReturnRestack(
            to: WindowID(6),
            fromRemovedSlot: nil
        )
        #expect(!core.pendingZOrderRestore)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }
}
