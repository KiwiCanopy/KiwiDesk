import Foundation
import Testing

@testable import KiwiDeskCore

/// Swap here asks your window's Desktop as it asks the picked
/// one's: a slow app's window is tracked for a beat after a Desktop
/// switch (#4262). Window 1 is yours, in Space 1, and window 2 the
/// picked one, in Space 2.
@Suite("Swap here with your window on another Desktop", .serialized)
@MainActor
struct SwapHerePartnerAwayTests {
    private let yours = WindowID(1)
    private let picked = WindowID(2)

    private func makeCore(yoursAway: Bool) -> KiwiCore {
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces =
            authorityTopology(mainCurrent: 10, secondaryCurrent: 20)
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        core.eventLoop.shadows.focusedWindow = { _ in nil }
        core.openOrFocus.activate = { _ in }
        for (id, space) in [(yours, SpaceID("1")), (picked, "2")] {
            core.state.workspaces.ensureSpace(space)
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: id,
                        pid: 900_234,
                        appName: "Notes",
                        appBundleID: "app.test.notes"
                    )
                )
            )
            core.state.workspaces.add(id, to: space)
        }
        core.state.workspaces.activate("1")
        core.state.workspaces.focus(yours, in: "1")
        core.windowIsOnShownDesktop = { [yours] in
            !yoursAway || $0 != yours
        }
        return core
    }

    /// Why the picked window's drawn row refuses the swap.
    private func row(_ core: KiwiCore) -> JumpSwapBlock? {
        core.jumpSnapshot().entries
            .first { $0.target == .window(picked) }?.swapBlock
    }

    /// The list leaves your window out, so the greyed row names it.
    @Test("your window is still named as yours", arguments: [false, true])
    func stillYours(yoursAway: Bool) throws {
        let core = makeCore(yoursAway: yoursAway)
        core.frontmostPIDProvider = { 900_234 }
        try #require(core.jumpFocusedWindow() == yours)
        let snapshot = core.jumpSnapshot()
        #expect(snapshot.yours?.target == .window(yours))
        #expect(snapshot.entries.map(\.target) == [.window(picked)])
    }

    @Test(
        "an open window trades only with yours here",
        arguments: [false, true]
    )
    func open(yoursAway: Bool) throws {
        let core = makeCore(yoursAway: yoursAway)
        try #require(core.focusedWindowID == yours)
        #expect(
            core.swapRefusal(.window(picked))
                == (yoursAway ? .nothingHere : nil)
        )
        #expect(row(core) == (yoursAway ? .nothingHere : nil))
        core.swapHere(.window(picked))
        let spaces = core.state.workspaces
        #expect(spaces.space(of: yours) == (yoursAway ? "1" : "2"))
        #expect(spaces.space(of: picked) == (yoursAway ? "2" : "1"))
    }

    @Test(
        "a minimized one is restored only for yours here",
        arguments: [false, true]
    )
    func minimized(yoursAway: Bool) throws {
        let core = makeCore(yoursAway: yoursAway)
        var restored: [WindowID] = []
        core.openOrFocus.deminiaturize = { restored.append($1) }
        var effects = AppliedEffects()
        core.state.applyWindowDestroyed(
            picked,
            wasMinimized: true,
            effects: &effects
        )
        try #require(core.focusedWindowID == yours)
        #expect(
            core.swapRefusal(.window(picked))
                == (yoursAway ? .nothingHere : nil)
        )
        #expect(row(core) == (yoursAway ? .nothingHere : nil))
        core.swapHere(.window(picked))
        #expect(restored == (yoursAway ? [] : [picked]))
    }
}
