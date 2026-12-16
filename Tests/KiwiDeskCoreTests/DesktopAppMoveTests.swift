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
    private let pid: pid_t = 900_100
    private let window = WindowID(7)
    private let other = WindowID(8)

    @MainActor
    private final class Calls {
        var assigned: [String] = []
        var pressed = 0
        var log: [String] = []
    }

    private func makeCore(bridge: Bool = false) -> (KiwiCore, Calls) {
        DesktopVerbBridge.reset()
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        NativeSpaces.activeSpaceIDOverride = 10
        pinTwoDisplays()
        WMBridge.classResolverOverride = {
            bridge ? desktopVerbBridgeClasses[$0] : nil
        }
        let core = makeTestCore()
        let calls = Calls()
        let memory = core.desktopMemory
        memory.appMove.isAvailable = { true }
        memory.appMove.assign = { pid, space in
            calls.assigned.append("\(pid) \(space)")
            return true
        }
        memory.keyPress.isAvailable = { true }
        memory.keyPress.read = { _ in .init(isOn: true, key: 18, flags: 0) }
        memory.keyPress.post = { _ in
            calls.pressed += 1
            return true
        }
        memory.keyPress.after = { _, _ in }
        core.openOrFocus.census = { _ in
            KiwiCore.AppWindowCensus(visible: 1, minimized: [])
        }
        core.onLog = { calls.log.append($0) }
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        track(core, window)
        return (core, calls)
    }

    private func teardown() {
        WMBridge.classResolverOverride = nil
        resetAuthorityOverrides()
    }

    private func track(
        _ core: KiwiCore,
        _ id: WindowID,
        pid: pid_t? = nil,
        overlay: Bool = false
    ) {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: id,
                    pid: pid ?? self.pid,
                    appName: "App",
                    isTransientOverlay: overlay
                )
            )
        )
    }

    private func park(_ core: KiwiCore, _ id: WindowID) {
        core.state.awayWindows[id] = AwayWindow(
            id: id,
            pid: pid,
            appName: "App",
            appBundleID: nil,
            nativeSpace: 11
        )
    }

    private func census(_ core: KiwiCore, _ id: WindowID, isUp: Bool) {
        let pid = pid
        core.desktopMemory.readCensus = { _ in
            DesktopCensus(
                hosts: [id: .init(space: 11, pid: pid, isUp: isUp)],
                shown: [10, 20]
            )
        }
    }

    private func move(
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
        case tracked, away, minimized, unknownAway, minimizedBeforeStart
    }

    @Test("a second window anywhere refuses", arguments: Second.allCases)
    func secondWindowRefuses(_ second: Second) {
        let (core, calls) = makeCore()
        defer { teardown() }
        switch second {
        case .tracked: track(core, other)
        case .away: park(core, other)
        case .minimized:
            track(core, other)
            core.state.rememberMinimized(other)
            core.state.apply(.windowDestroyed(other, wasMinimized: true))
            #expect(core.state.windows[other] == nil)
        case .unknownAway: census(core, other, isUp: true)
        case .minimizedBeforeStart:
            let other = other
            core.openOrFocus.census = { _ in
                KiwiCore.AppWindowCensus(visible: 1, minimized: [other])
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

    @Test("what is no window of the app does not refuse")
    func strangersDoNotCount() {
        let (core, _) = makeCore()
        defer { teardown() }
        track(core, WindowID(20), pid: 900_300)
        track(core, WindowID(21), overlay: true)
        // Closed on its hidden Desktop, not pruned yet.
        park(core, other)
        core.desktopMemory.readWindowSpace = { _ in .gone }
        // An app's background tabs are listed, never up.
        census(core, WindowID(22), isUp: false)
        #expect(!core.appHasOtherWindows(pid, than: window))
        let own = ProcessInfo.processInfo.processIdentifier
        #expect(core.appHasOtherWindows(own, than: window))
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
        func reason(_ id: WindowID, _ native: UInt64) -> AwayMoveRefusal? {
            core.awayMoveRefusal(id, toDesktop: native, follow: false)
        }
        #expect(reason(window, 11) == nil)
        park(core, other)
        #expect(reason(window, 11) == .severalWindows)
        #expect(reason(other, 21) == .severalWindows)
        // A shown Desktop's Space is a plain Space move.
        #expect(reason(window, 10) == nil)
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
