import ApplicationServices
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The pending-close mark behind #3876: minted only by a close press
/// on a standing plate, spent by the first sheet, dropped past its
/// bound, which is an expiry and never a trigger, and asked by the
/// loop before any AX read.
@Suite("Plate close mark (#3876)")
@MainActor
struct PlateSheetMarkTests {
    private let pid: pid_t = 900_383
    private let plated = WindowID(1)
    private let other = WindowID(2)
    private let cell = CGRect(x: 600, y: 0, width: 300, height: 80)

    private func makeCore(
        now: @escaping () -> Date = { Date(timeIntervalSince1970: 0) }
    ) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-plate-mark-\(UUID().uuidString)"
                )
        )
        core.onLog = { _ in }
        core.wallClock = now
        for id in [plated, other] {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(id: id, pid: pid, appName: "TextEdit")
                )
            )
        }
        core.eventLoop.elements[pid] = [
            plated: AXUIElementCreateApplication(pid + 1)
        ]
        core.windowActions.close = { $1(true) }
        _ = core.focusWindow(other, warp: false)
        return core
    }

    private func standPlate(_ core: KiwiCore) {
        core.tiler.cellPlates[SpaceID(1)] = [plated: cell]
        core.tiler.plateLedger.states[plated] = .parked
    }

    private func pressClose(_ core: KiwiCore) {
        core.plateOverlay.onButton(plated, .close)
    }

    @Test("A press with no standing plate marks nothing")
    func noPlateNoMark() {
        let core = makeCore()
        pressClose(core)
        #expect(!core.eventLoop.sheetFocus.awaits(pid))
        standPlate(core)
        core.openPlateUnderSheet(plated)
        #expect(core.state.workspaces.lastFocused == other)
    }

    @Test("A mark past its bound opens nothing")
    func expiredMark() {
        var now = Date(timeIntervalSince1970: 0)
        let core = makeCore(now: { now })
        standPlate(core)
        pressClose(core)
        #expect(core.eventLoop.sheetFocus.awaits(pid))
        now += TilingEngine.plateCloseBound + 1
        #expect(!core.eventLoop.sheetFocus.awaits(pid))
        core.openPlateUnderSheet(plated)
        #expect(core.state.workspaces.lastFocused == other)
    }

    /// The open checks the bound itself, not only the loop's ask.
    @Test("A mark past its bound opens nothing unasked")
    func expiredUnasked() {
        var now = Date(timeIntervalSince1970: 0)
        let core = makeCore(now: { now })
        standPlate(core)
        pressClose(core)
        now += TilingEngine.plateCloseBound + 1
        core.openPlateUnderSheet(plated)
        #expect(core.state.workspaces.lastFocused == other)
    }

    @Test("A focus move after the press stands the open down")
    func focusMovedStands() {
        let core = makeCore()
        standPlate(core)
        pressClose(core)
        let third = WindowID(3)
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: third, pid: pid, appName: "TextEdit")
            )
        )
        _ = core.focusWindow(third, warp: false)
        core.openPlateUnderSheet(plated)
        #expect(core.state.workspaces.lastFocused == third)
    }

    @Test("A press after the close press stands the open down")
    func pressStands() {
        var now = Date(timeIntervalSince1970: 0)
        let core = makeCore(now: { now })
        standPlate(core)
        pressClose(core)
        now += 1
        core.lastLeftClick = (now, .zero, nil)
        core.openPlateUnderSheet(plated)
        #expect(core.state.workspaces.lastFocused == other)
    }

    /// The close button's own click lands before its mark, so it
    /// is no act since.
    @Test("The close click itself stands nothing down")
    func ownClickKeeps() {
        var now = Date(timeIntervalSince1970: 0)
        let core = makeCore(now: { now })
        standPlate(core)
        core.lastLeftClick = (now, .zero, nil)
        now += 0.1
        pressClose(core)
        core.openPlateUnderSheet(plated)
        #expect(core.state.workspaces.lastFocused == plated)
    }

    @Test("A second sheet report opens nothing")
    func spentOnce() {
        let core = makeCore()
        standPlate(core)
        pressClose(core)
        core.openPlateUnderSheet(plated)
        #expect(core.state.workspaces.lastFocused == plated)
        #expect(!core.eventLoop.sheetFocus.awaits(pid))
        _ = core.focusWindow(other, warp: false)
        core.openPlateUnderSheet(plated)
        #expect(core.state.workspaces.lastFocused == other)
    }

    @Test("Forgetting the plate drops its mark")
    func forgetDrops() {
        let core = makeCore()
        standPlate(core)
        pressClose(core)
        core.tiler.forgetPlate(plated)
        #expect(!core.eventLoop.sheetFocus.awaits(pid))
    }

    @Test("A re-key carries the mark")
    func rekeyCarries() {
        let core = makeCore()
        standPlate(core)
        pressClose(core)
        let next = WindowID(9)
        core.tiler.rekeyPlate(plated, to: next)
        let live = core.tiler.livePlateCloses(now: core.wallClock())
        #expect(live == [next])
    }

    /// The whole path through the loop: a focus report naming the
    /// sheet, read through the seam, opens the window, so the
    /// awaits and onParent wirings both reach the core.
    @Test("An untracked sheet report opens the marked window")
    func reportOpens() {
        let core = makeCore()
        standPlate(core)
        pressClose(core)
        let parent = AXUIElementCreateApplication(pid + 1)
        core.eventLoop.sheetFocus.readParent = { _ in parent }
        core.eventLoop.classifyUntrackedFocus(
            id: WindowID(77),
            pid: pid,
            bundleID: "com.apple.TextEdit",
            isAccessory: false,
            element: AXUIElementCreateApplication(pid + 2),
            channel: "focus"
        )
        #expect(core.state.workspaces.lastFocused == plated)
    }
}
