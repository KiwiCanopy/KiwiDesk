import Foundation
import Testing

@testable import KiwiDeskCore

/// What `appHasOtherWindows` must not count (#3943): each entry alone
/// would refuse a one-window app's move.
extension DesktopAppMoveTests {
    @Test("what is no window of the app does not refuse")
    func strangersDoNotCount() {
        let (core, _) = makeCore()
        defer { teardown() }
        track(core, WindowID(20), pid: 900_300)
        let popup = WindowID(21)
        track(core, popup, overlay: true, titled: false)
        core.desktopMemory.appMove.listed = { [window] _ in
            [window, popup]
        }
        // An app's background tabs are listed, never up.
        census(core, WindowID(22), isUp: false)
        #expect(!core.appHasOtherWindows(pid, than: window))
        let own = ProcessInfo.processInfo.processIdentifier
        #expect(core.appHasOtherWindows(own, than: window))
    }

    @Test("another app's hidden and minimized windows do not count")
    func otherAppsDoNotCount() {
        let (core, _) = makeCore()
        defer { teardown() }
        let stranger: pid_t = 900_300
        core.state.awayWindows[other] = AwayWindow(
            id: other,
            pid: stranger,
            appName: "Other",
            appBundleID: nil,
            nativeSpace: 11
        )
        minimize(core, WindowID(23), pid: stranger)
        core.desktopMemory.readCensus = { _ in
            DesktopCensus(
                hosts: [
                    WindowID(24): .init(space: 11, pid: stranger, isUp: true)
                ],
                shown: [10, 20]
            )
        }
        #expect(!core.appHasOtherWindows(pid, than: window))
    }

    @Test("the moved window is not another window, in any record")
    func itselfDoesNotCount() {
        let (core, _) = makeCore()
        defer { teardown() }
        let away = WindowID(9)
        park(core, away)
        minimize(core, away, pid: pid)
        census(core, away, isUp: true)
        core.desktopMemory.appMove.listed = { _ in [away] }
        core.state.apply(.windowDestroyed(window, wasMinimized: false))
        #expect(!core.appHasOtherWindows(pid, than: away))
    }

    /// Neither record hears a window close on a hidden Desktop or in
    /// the Dock.
    @Test("a record whose window is gone does not count")
    func closedWindowsDoNotCount() {
        let (core, _) = makeCore()
        defer { teardown() }
        park(core, other)
        #expect(core.appHasOtherWindows(pid, than: window))
        core.desktopMemory.readWindowSpace = { _ in .gone }
        #expect(!core.appHasOtherWindows(pid, than: window))
        core.state.awayWindows = [:]
        minimize(core, other, pid: pid)
        #expect(!core.appHasOtherWindows(pid, than: window))
    }

    /// A shown Desktop's windows are tracked or AX-listed, which tell
    /// a window from a surface.
    @Test("a surface on a shown Desktop does not count")
    func shownSurfacesDoNotCount() {
        let (core, _) = makeCore()
        defer { teardown() }
        let pid = pid
        core.desktopMemory.readCensus = { _ in
            DesktopCensus(
                hosts: [WindowID(22): .init(space: 10, pid: pid, isUp: true)],
                shown: [10, 20]
            )
        }
        #expect(!core.appHasOtherWindows(pid, than: window))
    }

    /// A shadow (#1785) stays one once its host left the list, as a
    /// host on another Desktop has.
    @Test("a shadow window on a hidden Desktop does not count")
    func shadowsDoNotCount() {
        let (core, _) = makeCore()
        defer { teardown() }
        census(core, other, isUp: true)
        #expect(core.appHasOtherWindows(pid, than: window))
        core.eventLoop.shadows.record(other, host: window, pid: pid)
        core.eventLoop.shadows.prune(pid: pid, listed: [])
        #expect(!core.appHasOtherWindows(pid, than: window))
        // Content makes it a window again.
        core.eventLoop.shadows.clear(other, pid: pid)
        #expect(core.appHasOtherWindows(pid, than: window))
    }

    /// Its host closed, a shell asked again is tracked as a tile and
    /// counts as one.
    @Test("a shadow tracked since counts again")
    func trackedShadowCounts() {
        let (core, _) = makeCore()
        defer { teardown() }
        core.eventLoop.shadows.record(other, host: window, pid: pid)
        core.eventLoop.shadows.prune(pid: pid, listed: [])
        track(core, other)
        #expect(!core.appHasOtherWindows(pid, than: window))
        core.eventLoop.shadows.endWait(other, pid: pid)
        #expect(core.appHasOtherWindows(pid, than: window))
    }

    private func minimize(_ core: KiwiCore, _ id: WindowID, pid: pid_t) {
        track(core, id, pid: pid)
        core.state.rememberMinimized(id)
        core.state.apply(.windowDestroyed(id, wasMinimized: true))
        #expect(core.state.minimizeOrder.contains { $0.id == id })
    }
}
