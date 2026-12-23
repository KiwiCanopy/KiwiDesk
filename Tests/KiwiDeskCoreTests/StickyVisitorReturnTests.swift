import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A sticky window that stays on its Desktop, left focused on
/// Space "2" with its home "1" (#4233): #1207's memory files it
/// under "1", so the departure owes it the focus. Its app may list
/// it again before the settle or after. The #1564 suite's topology,
/// with no bridge, so nothing is carried.
@Suite("Sticky visitor's return focus (#4233)", .serialized)
@MainActor
struct StickyVisitorReturnTests {
    private let sticky = WindowID(1)
    private let other = WindowID(2)
    /// Keeps "1" from being empty: a return into a Space with no
    /// focus takes it at the fold, and no debt would be measured.
    private let resident = WindowID(9)

    private func makeCore() -> KiwiCore {
        let core = makeAuthorityCore()
        pinMain(core, to: 10)
        pinTwoDisplays(core)
        core.desktopMemory.readActiveSpaceIsUser = { true }
        core.desktopMemory.readWindowSpace = { _ in .hosted(10) }
        connectAuthority(
            core,
            [
                authorityDisplay(1, "A"),
                authorityDisplay(2, "B", x: 100),
            ]
        )
        for space in [SpaceID("1"), SpaceID("2")] {
            core.state.workspaces.ensureSpace(space)
            core.state.workspaces.assign(space, to: DisplayID(1))
        }
        core.state.workspaces.activate(SpaceID("1"))
        for id in [resident, other, sticky] {
            core.state.apply(.windowCreated(window(id)))
        }
        core.state.setSticky(sticky, .global)
        core.lastDesktop = .number(1)
        core.desktopMemory.lastDesktopSpace = 10
        core.desktopMemory.lastDisplaySpaces = [
            "UUID-A": 10, "UUID-B": 20,
        ]
        core.state.workspaces.add(other, to: SpaceID("2"))
        core.state.workspaces.focus(resident, in: SpaceID("1"))
        core.state.workspaces.activate(SpaceID("2"))
        core.handle(.windowFocused(other))
        core.handle(.windowFocused(sticky))
        return core
    }

    private func window(_ id: WindowID) -> ManagedWindow {
        ManagedWindow(id: id, pid: 1, appName: "App")
    }

    private func pinMain(_ core: KiwiCore, to space: UInt64) {
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: space,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = space
    }

    /// `id`'s app stops listing it, and the ledger files it.
    private func leave(_ core: KiwiCore, _ id: WindowID, to host: UInt64) {
        core.state.apply(.windowDestroyed(id, wasMinimized: false))
        core.state.awayWindows[id] = AwayWindow(
            id: id,
            pid: 1,
            appName: "App",
            appBundleID: nil,
            nativeSpace: host
        )
    }

    /// Leaves Desktop 10 with the visitor focused and comes back,
    /// the window filed away on `host` and not listed yet.
    private func roundTrip(_ core: KiwiCore, awayOn host: UInt64) {
        pinMain(core, to: 11)
        core.handle(.desktopChanged)
        leave(core, sticky, to: host)
        pinMain(core, to: 10)
        core.handle(.desktopChanged)
    }

    private func settle(_ core: KiwiCore) {
        core.desktopSettle(ifStill: core.desktopMemory.lastDesktopSpace)
    }

    @Test("back before the settle, it takes the focus there")
    func paidAtTheSettle() {
        let core = makeCore()
        #expect(core.state.workspaces.space(of: sticky) == SpaceID("1"))
        roundTrip(core, awayOn: 10)
        #expect(core.desktopMemory.stickyReturn?.window == sticky)
        // Alone: the older memory of "2" does not compete.
        #expect(core.desktopMemory.returnFocus.owed() == nil)
        core.handle(.windowCreated(window(sticky)))
        #expect(core.state.workspaces.lastFocused != sticky)
        settle(core)
        #expect(core.state.workspaces.lastFocused == sticky)
    }

    /// A fast app's window has left state when the handler runs.
    @Test("gone before the switch is handled, it is still owed")
    func leftAheadOfTheHandler() {
        let core = makeCore()
        leave(core, sticky, to: 10)
        pinMain(core, to: 11)
        core.handle(.desktopChanged)
        #expect(core.desktopMemory.stickyLeft[10] == sticky)
        pinMain(core, to: 10)
        core.handle(.desktopChanged)
        #expect(core.desktopMemory.stickyReturn?.window == sticky)
    }

    /// `other` is remembered in "2" and not listed yet either, so
    /// #1207 would owe it: its arrival must not take the focus.
    @Test("still due, it is owed alone")
    func owedAlone() {
        let core = makeCore()
        pinMain(core, to: 11)
        core.handle(.desktopChanged)
        leave(core, sticky, to: 10)
        leave(core, other, to: 10)
        let left = core.desktopMemory.honoredFocus[SpaceID("2")]?[10]
        #expect(left == other)
        pinMain(core, to: 10)
        core.handle(.desktopChanged)
        #expect(core.desktopMemory.stickyReturn?.window == sticky)
        #expect(core.desktopMemory.returnFocus.owed() == nil)
    }

    @Test("back after the settle, it takes the focus at its arrival")
    func paidAtTheArrival() {
        let core = makeCore()
        var lines: [String] = []
        core.onLog = { lines.append($0) }
        roundTrip(core, awayOn: 10)
        settle(core)
        #expect(lines.contains { $0.contains("settle refocus stands") })
        #expect(core.desktopMemory.stickyReturn?.window == sticky)
        core.handle(.windowCreated(window(sticky)))
        #expect(core.state.workspaces.lastFocused == sticky)
        #expect(core.desktopMemory.stickyReturn == nil)
    }

    /// The bound #1207's debt has: the user is typing elsewhere.
    @Test("back past the bound, it leaves the focus alone")
    func lateDebtExpires() {
        let core = makeCore()
        let start = Date()
        core.wallClock = { start }
        roundTrip(core, awayOn: 10)
        settle(core)
        core.wallClock = {
            start.addingTimeInterval(FollowFocusIntent.drainWindow)
        }
        core.handle(.windowCreated(window(sticky)))
        #expect(core.state.workspaces.lastFocused != sticky)
        #expect(core.desktopMemory.stickyReturn == nil)
    }

    @Test("back after a Space switch, it leaves the focus alone")
    func lateDebtKeepsItsSpace() {
        let core = makeCore()
        roundTrip(core, awayOn: 10)
        settle(core)
        core.state.workspaces.ensureSpace(SpaceID("3"))
        core.state.workspaces.assign(SpaceID("3"), to: DisplayID(1))
        core.state.workspaces.activate(SpaceID("3"))
        core.handle(.windowCreated(window(sticky)))
        #expect(core.state.workspaces.lastFocused != sticky)
        #expect(core.desktopMemory.stickyReturn == nil)
    }

    @Test("a focus honored after the settle ends the late debt")
    func laterFocusEndsIt() {
        let core = makeCore()
        roundTrip(core, awayOn: 10)
        settle(core)
        core.handle(.windowFocused(other))
        #expect(core.desktopMemory.stickyReturn == nil)
        core.handle(.windowCreated(window(sticky)))
        #expect(core.state.workspaces.lastFocused == other)
    }

    /// The chosen window's home is elsewhere too: where it is drawn
    /// decides, not where it is filed.
    @Test("another sticky window's focus ends the late debt")
    func laterStickyFocusEndsIt() {
        let core = makeCore()
        let chosen = WindowID(3)
        core.state.apply(.windowCreated(window(chosen)))
        core.state.setSticky(chosen, .global)
        core.state.workspaces.add(chosen, to: SpaceID("1"))
        roundTrip(core, awayOn: 10)
        settle(core)
        core.handle(.windowFocused(chosen))
        #expect(core.desktopMemory.stickyReturn == nil)
    }

    /// Moved to another Desktop since: it is not coming back here.
    @Test("a window now on another Desktop is owed nothing")
    func movedAwayOwesNothing() {
        let core = makeCore()
        roundTrip(core, awayOn: 11)
        #expect(core.desktopMemory.stickyReturn == nil)
        settle(core)
        #expect(core.state.workspaces.lastFocused == other)
    }
}
