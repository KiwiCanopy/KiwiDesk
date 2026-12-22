import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// #3024: a new window arriving with the focus pans the row, so it
/// owes the scrolling restore a focus move owes (#2985). The fold
/// grants that focus, so the report that follows asks of no move and
/// the arrival is the one door that can arm it. Driven through
/// `handle`, so a lost call site reds here. Same fixture as
/// `ZOrderScrollingArmTests`: 460 pt slots in 1440 pt, focus on 4.
@Suite(
    "A new window that pans the row arms a restore (#3024)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct ZOrderScrollingArrivalArmTests {
    private func makeCore(tiles: Int = 6) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-scroll-arrival-\(UUID().uuidString)"
                )
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 875)
        }
        for id in Array(1...tiles) + [7] {
            core.state.apply(.windowCreated(window(id, floating: id == 7)))
        }
        let space = try #require(
            core.state.workspaces.space(of: WindowID(1))
        )
        #expect(
            core.execute(
                "set_mode",
                args: [.string(space.raw), .string("scrolling")]
            ).isSuccess
        )
        #expect(
            core.execute(
                "scroll.set_slot_size",
                args: [.number(460)]
            ).isSuccess
        )
        core.focusWindow(WindowID(UInt32(min(4, tiles))), warp: false)
        core.tiler.animation.cancelAll(snapToTargets: true)
        core.pendingZOrderRestore = false
        core.deferred.cancel(.floatRaise)
        core.zOrderRaiseEchoes = [:]
        core.selfRaiseStamps = [:]
        return core
    }

    private func window(_ id: Int, floating: Bool = false) -> ManagedWindow {
        ManagedWindow(
            id: WindowID(UInt32(id)),
            pid: pid_t(900_000 + id),
            appName: "App\(id)",
            isFloating: floating
        )
    }

    /// Holds a scheduled restore pending instead of firing it.
    private func startDummyPan(_ core: KiwiCore) throws {
        let screen = try #require(NSScreen.screens.first)
        core.tiler.animation.animate(
            window: WindowID(999),
            on: screen,
            from: CGRect(x: 0, y: 0, width: 100, height: 100),
            to: CGRect(x: 800, y: 0, width: 100, height: 100)
        )
        #expect(core.tiler.animation.activeCount > 0)
    }

    private func offset(_ core: KiwiCore) -> CGFloat? {
        core.activeSpace?.scrollRest?.offset
    }

    /// The fold moved the focus, so no focus raise lifts the floats
    /// back over the restore: the arm owes them, as a close does.
    @Test("An arrival that pans arms and owes the floats")
    func panningArrivalArms() throws {
        let core = try makeCore()
        let before = offset(core)
        try startDummyPan(core)
        core.handle(.windowCreated(window(8)))
        #expect(core.focusedWindowID == WindowID(8))
        #expect(offset(core) != before)
        #expect(core.pendingZOrderRestore)
        #expect(core.deferred.isScheduled(.floatRaise))
        core.deferred.cancel(.floatRaise)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    /// The report that follows reads its own window as the focus, so
    /// it arms nothing: the arrival's own arm is the only one.
    @Test("The arrival's report arms nothing of its own")
    func arrivalReportArmsNothing() throws {
        let core = try makeCore()
        try startDummyPan(core)
        core.handle(.windowCreated(window(8)))
        core.pendingZOrderRestore = false
        core.handle(.windowFocused(WindowID(8)))
        #expect(!core.pendingZOrderRestore)
        core.deferred.cancel(.floatRaise)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    /// Another app holds the keys: the window takes no focus (#3152),
    /// moves no row, and no restore re-asserts a focus it never had.
    @Test("A background arrival arms nothing")
    func backgroundArrivalArmsNothing() throws {
        let core = try makeCore()
        core.eventLoop.lastActivePid = 900_004
        try startDummyPan(core)
        core.handle(.windowCreated(window(8)))
        #expect(core.focusedWindowID == WindowID(4))
        #expect(!core.pendingZOrderRestore)
        #expect(!core.deferred.isScheduled(.floatRaise))
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    /// A row that fits has no pile for the restore to order.
    @Test("An arrival into a row that fits arms nothing")
    func fittingArrivalArmsNothing() throws {
        let core = try makeCore(tiles: 1)
        try startDummyPan(core)
        core.handle(.windowCreated(window(8)))
        #expect(core.focusedWindowID == WindowID(8))
        #expect(!core.pendingZOrderRestore)
        #expect(!core.deferred.isScheduled(.floatRaise))
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    /// A focus the row does not hold is no move along it (#418).
    @Test("An arrival over a focused float arms nothing")
    func floatFocusArrivalArmsNothing() throws {
        let core = try makeCore()
        core.focusWindow(WindowID(7), warp: false)
        core.tiler.animation.cancelAll(snapToTargets: true)
        core.pendingZOrderRestore = false
        core.deferred.cancel(.floatRaise)
        try startDummyPan(core)
        let before = offset(core)
        core.handle(.windowCreated(window(8)))
        #expect(core.focusedWindowID == WindowID(8))
        #expect(offset(core) != before)
        #expect(!core.pendingZOrderRestore)
        core.deferred.cancel(.floatRaise)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }
}
