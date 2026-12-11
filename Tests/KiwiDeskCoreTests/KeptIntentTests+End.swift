import Foundation
import Testing

@testable import KiwiDeskCore

/// The ends that file a window's record into the title memory: a
/// close, a close found while away and the app's exit (#3846).
extension KeptIntentTests {
    @Test("a close files the intents for a reopen")
    func closeFiles() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        arrive(core)
        core.state.setFloating(id, true)
        core.state.setSticky(id, .global)
        close(core, id)
        #expect(core.state.keptIntents.isEmpty)
        arrive(core, WindowID(2))
        #expect(floats(core, WindowID(2)) == true)
        #expect(sticky(core, WindowID(2)) == .global)
    }

    /// The census's prune is the close of an away window, filed under
    /// the title the window left with.
    @Test("a close found while away files them too")
    func awayCloseFiles() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        arrive(core)
        core.state.setFloating(id, true)
        core.state.setSticky(id, .display)
        leave(core, .desktopSwitch)
        #expect(core.state.awayWindows[id] != nil)
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.desktopMemory.readCensus = { _ in
            DesktopCensus(hosts: [:], shown: [1])
        }
        core.refreshAwayWindows()
        #expect(core.state.keptIntents.isEmpty)
        arrive(core, WindowID(2))
        #expect(floats(core, WindowID(2)) == true)
        #expect(sticky(core, WindowID(2)) == .display)
    }

    /// Windows up, hidden and minimized at the exit all end with it.
    @Test("an app's exit files every window's intents")
    func exitFiles() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        let ids = [WindowID(1), WindowID(2), WindowID(3)]
        for (window, title) in zip(ids, ["A", "B", "C"]) {
            arrive(core, window, title: title)
            core.state.setFloating(window, true)
        }
        leave(core, .hide, ids[1])
        leave(core, .minimize, ids[2])
        core.handle(.appTerminated(pid: Self.pid))
        #expect(core.state.keptIntents.isEmpty)
        for (window, title) in zip([4, 5, 6], ["A", "B", "C"]) {
            arrive(core, WindowID(UInt32(window)), title: title)
            #expect(floats(core, WindowID(UInt32(window))) == true)
        }
    }

    /// Of namesakes the last to leave wins. The event loop closes an
    /// exiting app's live windows ahead of `.appTerminated`, so the
    /// ones that left before are filed after them.
    @Test(
        "at an exit the live window's sticky scope wins",
        arguments: [false, true],
        [StickyScope.none, .global]
    )
    func exitKeepsTheLiveScope(detached: Bool, live: StickyScope) {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        let gone = WindowID(9)
        let up = WindowID(5)
        for window in [gone, up] { arrive(core, window) }
        core.state.setSticky(gone, live == .none ? .global : .none)
        core.state.setSticky(up, live)
        leave(core, .minimize, gone)
        if detached { close(core, up) }
        core.handle(.appTerminated(pid: Self.pid))
        #expect(core.state.keptIntents.isEmpty)
        let reopened = WindowID(10)
        arrive(core, reopened)
        #expect(sticky(core, reopened) == live)
    }

    /// Both left; the one found closed last left first.
    @Test("the order windows left in decides, not the order they end")
    func leavingOrderDecides() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        let first = WindowID(2)
        let second = WindowID(1)
        for window in [first, second] { arrive(core, window) }
        core.state.setSticky(first, .display)
        core.state.setSticky(second, .global)
        leave(core, .hide, first)
        leave(core, .hide, second)
        core.state.endWindowRecords(of: second)
        core.state.endWindowRecords(of: first)
        arrive(core, WindowID(3))
        #expect(sticky(core, WindowID(3)) == .global)
    }
}
