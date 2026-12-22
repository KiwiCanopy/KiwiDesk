import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Where macOS refuses the bridge, a window moves to another Desktop
/// as the one window of its app, and an app with more windows is
/// refused (#3943). Over the #888 fixture: Desktops 1–2 on `UUID-A`
/// (ids 10, 11), 3–4 on `UUID-B` (20, 21), 1 and 3 shown.
/// `WMBridge.classResolverOverride` is process-global, so serialized
/// and synchronous.
@Suite("Desktop move of a whole app (#3943)", .serialized)
@MainActor
struct DesktopAppMoveTests {
    let pid: pid_t = 900_100
    let window = WindowID(7)
    let other = WindowID(8)

    @MainActor
    final class Calls {
        var assigned: [String] = []
        var pressed = 0
        var log: [String] = []
    }

    func makeCore(bridge: Bool = false) -> (KiwiCore, Calls) {
        DesktopVerbBridge.reset()
        WMBridge.classResolverOverride = {
            bridge ? desktopVerbBridgeClasses[$0] : nil
        }
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        let calls = Calls()
        let memory = core.desktopMemory
        memory.appMove.isAvailable = { true }
        memory.appMove.assign = { pid, space in
            calls.assigned.append("\(pid) \(space)")
            return true
        }
        memory.appMove.listed = { [pid, window] in
            $0 == pid ? [window] : []
        }
        memory.keyPress.isAvailable = { true }
        memory.keyPress.read = { _ in .init(isOn: true, key: 18, flags: 0) }
        memory.keyPress.post = { _ in
            calls.pressed += 1
            return true
        }
        memory.keyPress.after = { _, _ in }
        core.onLog = { calls.log.append($0) }
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        track(core, window)
        return (core, calls)
    }

    func teardown() {
        WMBridge.classResolverOverride = nil
        resetAuthorityOverrides()
    }

    func track(
        _ core: KiwiCore,
        _ id: WindowID,
        pid: pid_t? = nil,
        overlay: Bool = false,
        titled: Bool? = nil
    ) {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: id,
                    pid: pid ?? self.pid,
                    appName: "App",
                    isTransientOverlay: overlay,
                    hasTitlebarButton: titled
                )
            )
        )
    }

    func park(_ core: KiwiCore, _ id: WindowID) {
        core.state.awayWindows[id] = AwayWindow(
            id: id,
            pid: pid,
            appName: "App",
            appBundleID: nil,
            nativeSpace: 11
        )
    }

    func census(_ core: KiwiCore, _ id: WindowID, isUp: Bool) {
        let pid = pid
        core.desktopMemory.readCensus = { _ in
            DesktopCensus(
                hosts: [id: .init(space: 11, pid: pid, isUp: isUp)],
                shown: [10, 20]
            )
        }
    }

    func move(
        _ core: KiwiCore,
        _ id: WindowID,
        follow: Bool = false
    ) -> CommandResponse {
        core.execute(
            follow ? "move_to_desktop_and_follow" : "move_to_desktop",
            args: [.number(2), .null, .number(Double(id.raw))]
        )
    }

    /// The second call ends the assignment, so the app's next window
    /// opens where the user is.
    @Test("the one window of an app moves, and the assignment ends")
    func movesAndReleases() {
        let (core, calls) = makeCore()
        defer { teardown() }
        #expect(core.canMoveToDesktops)
        #expect(!core.canDriveDesktops)
        #expect(move(core, window).isSuccess)
        #expect(calls.assigned == ["\(pid) 11", "\(pid) 0"])
        #expect(calls.pressed == 0)
        #expect(core.deferred.isScheduled(.desktopMoveReap))
    }

    @Test("a follow moves the app, then switches by key")
    func follows() {
        let (core, calls) = makeCore()
        defer { teardown() }
        #expect(move(core, window, follow: true).isSuccess)
        #expect(calls.assigned == ["\(pid) 11", "\(pid) 0"])
        #expect(calls.pressed == 1)
        #expect(core.followFocus.owed() == window)
        #expect(core.state.windows[window] == nil)
    }

    @Test("a window on a hidden Desktop moves the same way")
    func movesAway() {
        let (core, calls) = makeCore()
        defer { teardown() }
        let away = WindowID(9)
        core.state.awayWindows[away] = AwayWindow(
            id: away,
            pid: 900_200,
            appName: "Away",
            appBundleID: nil,
            nativeSpace: 11
        )
        #expect(
            core.execute(
                "move_to_desktop",
                args: [.number(1), .null, .number(9)]
            ).isSuccess
        )
        #expect(calls.assigned == ["900200 10", "900200 0"])
    }

    enum Second: CaseIterable {
        case tracked, accessory, away, minimized, unknownAway, unrecorded
    }

    @Test("a second window anywhere refuses", arguments: Second.allCases)
    func secondWindowRefuses(_ second: Second) {
        let (core, calls) = makeCore()
        defer { teardown() }
        switch second {
        case .tracked: track(core, other)
        // A Dock-less app's window is an overlay with a title bar.
        case .accessory: track(core, other, overlay: true, titled: true)
        case .away: park(core, other)
        case .minimized:
            track(core, other)
            core.state.rememberMinimized(other)
            core.state.apply(.windowDestroyed(other, wasMinimized: true))
            #expect(core.state.windows[other] == nil)
        case .unknownAway: census(core, other, isUp: true)
        // Hidden with its app, or minimized before KiwiDesk started.
        case .unrecorded:
            core.desktopMemory.appMove.listed = { [window, other] _ in
                [window, other]
            }
        }
        for follow in [false, true] {
            calls.log = []
            #expect(
                move(core, window, follow: follow).error
                    == KiwiCore.singleWindowAppsOnly
            )
            // The pill's own line: it is asked for on this window.
            #expect(
                calls.log.contains("\(KiwiCore.singleWindowAppsOnly): w7")
            )
        }
        #expect(calls.assigned.isEmpty)
        #expect(calls.pressed == 0)
        #expect(core.state.windows[window] != nil)
    }

    /// The slower route's reap must not read the window before it
    /// left (#3943); the bridge keeps its own beat.
    @Test("the no-follow reap waits for the route", arguments: [false, true])
    func reapWaits(bridge: Bool) {
        let (core, _) = makeCore(bridge: bridge)
        defer { teardown() }
        #expect(
            core.moveReapDelay
                == (bridge ? .milliseconds(400) : AppDesktopMove.settle)
        )
        #expect(AppDesktopMove.settle > .milliseconds(500))
        #expect(
            core.followReapDelay
                == (bridge ? .milliseconds(700) : DesktopKeyPress.settle)
        )
    }

    @Test("with the bridge a busy app's window still moves alone")
    func bridgeUnchanged() {
        let (core, calls) = makeCore(bridge: true)
        defer { teardown() }
        track(core, other)
        #expect(move(core, window).isSuccess)
        #expect(
            DesktopVerbBridge.moves.map(\.0)
                == [[NSNumber(value: window.raw)]]
        )
        #expect(calls.assigned.isEmpty)
    }

    @Test("the overview is told why, for a shown window and a hidden one")
    func overviewReason() {
        let (core, calls) = makeCore()
        defer { teardown() }
        func reason(_ id: WindowID, _ native: UInt64) -> OverviewMoveRefusal? {
            core.overviewMoveRefusal(
                id,
                toDesktop: native,
                into: "2",
                follow: false
            )
        }
        #expect(reason(window, 11) == nil)
        park(core, other)
        #expect(reason(window, 11) == .severalWindows)
        #expect(reason(other, 21) == .severalWindows)
        // A shown Desktop's Space is a plain Space move.
        #expect(reason(window, 10) == nil)
        // The verb names a hidden window's reason, and moves nothing.
        #expect(move(core, other).error == KiwiCore.singleWindowAppsOnly)
        core.state.apply(.windowFullscreenChanged(window, isFullscreen: true))
        #expect(core.state.windows[window]?.isFullscreen == true)
        #expect(reason(window, 11) == .fullScreen)
        core.state.apply(.windowFullscreenChanged(window, isFullscreen: false))
        core.desktopMemory.appMove.isAvailable = { false }
        #expect(reason(window, 11) == .noDesktopBridge)
        #expect(calls.assigned.isEmpty)
    }

    /// Opening sends a window of any app, so it keeps to the bridge.
    @Test("open_in_background still refuses a Desktop")
    func openInBackgroundRefuses() {
        let (core, _) = makeCore()
        defer { teardown() }
        #expect(
            core.execute(
                "open_in_background",
                args: [.string("com.example.app"), .null, .number(2)]
            ).error == KiwiCore.noDesktopRoute
        )
    }

    @Test("a refused assignment moves nothing; a kept one is logged")
    func refusedAssign() {
        let move = AppDesktopMove()
        var asked: [UInt64] = []
        var log: [String] = []
        move.onLog = { log.append($0) }
        move.assign = { _, space in
            asked.append(space)
            return false
        }
        move.isAvailable = { false }
        #expect(!move.move(5, to: 11))
        #expect(asked.isEmpty)
        move.isAvailable = { true }
        #expect(!move.move(5, to: 11))
        #expect(asked == [11])
        move.assign = { _, space in space != 0 }
        #expect(move.move(5, to: 11))
        #expect(log.count == 1)
    }
}
