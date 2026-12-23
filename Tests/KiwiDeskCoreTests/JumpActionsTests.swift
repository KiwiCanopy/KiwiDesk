import Foundation
import Testing

@testable import KiwiDeskCore

// MARK: - Bridge fakes (the resolver seam, never the machine)

private enum Bridge {
    nonisolated(unsafe) static var moves: [([NSNumber], UInt64)] = []
}

private final class FakePlistArrayResult: NSObject {
    @objc let propertyListArray: [[String: Any]]
    init(propertyListArray: [[String: Any]]) {
        self.propertyListArray = propertyListArray
    }
}

private final class FakeCopyManagedDisplaySpaces: NSObject {
    @objc override init() {}
    @objc func performWithWMBridgeDelegate() -> AnyObject? {
        FakePlistArrayResult(propertyListArray: [["Spaces": []]])
    }
}

private final class FakeMoveWindows: NSObject {
    private let windows: [NSNumber]
    private let space: UInt64

    @objc(initWithWindows:spaceID:)
    init(windows: [NSNumber], spaceID: UInt64) {
        self.windows = windows
        space = spaceID
    }

    @objc func performWithWMBridgeDelegate() {
        Bridge.moves.append((windows, space))
    }
}

private let bridgeClasses: [String: AnyClass] = [
    "CopyManagedDisplaySpacesOperation":
        FakeCopyManagedDisplaySpaces.self,
    "MoveWindowsToManagedSpaceOperation": FakeMoveWindows.self,
]

// MARK: - Suite

/// Jump to window's Jump and Move here (#1875), over the doors
/// they reuse: the Space Bar pick, the away reach, the restore,
/// `move_to_space` and gather's hop. Topology: the #888 fixture.
@Suite("Jump to window actions (#1875)", .serialized)
@MainActor
struct JumpActionsTests {
    private let pid: pid_t = 100
    private let bundle = "app.test.notes"

    private func makeCore(bridge: Bool = true) -> KiwiCore {
        Bridge.moves = []
        WMBridge.classResolverOverride = { name in
            bridge ? bridgeClasses[name] : nil
        }
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        for space in ["1", "2"] {
            core.state.workspaces.ensureSpace(SpaceID(space))
        }
        core.state.workspaces.activate("1")
        return core
    }

    private func teardown() {
        WMBridge.classResolverOverride = nil
    }

    private func track(
        _ core: KiwiCore,
        _ id: UInt32,
        in space: String,
        fullscreen: Bool = false,
        sticky: StickyScope = .none
    ) {
        var window = ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Notes",
            appBundleID: bundle
        )
        window.isFullscreen = fullscreen
        window.stickyScope = sticky
        core.state.apply(.windowCreated(window))
        core.state.workspaces.add(WindowID(id), to: SpaceID(space))
    }

    private func park(_ core: KiwiCore) {
        core.state.awayWindows[WindowID(7)] = AwayWindow(
            id: WindowID(7),
            pid: pid,
            appName: "Notes",
            appBundleID: bundle,
            nativeSpace: 11
        )
        core.state.rememberedSpaces[WindowID(7)] = .departed("2")
        let host = DesktopCensus.Host(space: 11, pid: pid, isUp: true)
        core.desktopMemory.readCensus = { spaces in
            DesktopCensus(
                hosts: [WindowID(7): host],
                shown: Set(spaces.filter(\.isCurrent).map(\.id))
            )
        }
    }

    @Test("a window here takes the focus")
    func jumpHere() {
        let core = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        track(core, 2, in: "1")
        core.state.workspaces.focus(WindowID(1), in: "1")
        core.jump(to: .window(WindowID(2)))
        #expect(core.state.workspaces.lastFocused == WindowID(2))
    }

    @Test("a window on another Space switches there")
    func jumpSwitches() {
        let core = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        track(core, 2, in: "2")
        core.jump(to: .window(WindowID(2)))
        #expect(core.state.workspaces.activeSpace == "2")
        #expect(core.state.workspaces["2"]?.focused == WindowID(2))
    }

    /// Its slot's take-out refuses on another Desktop, so the pick
    /// goes there and owes the focus that takes it out (#4233).
    @Test("a pocketed window on an away Desktop is reached")
    func jumpReachesAwayPocketed() {
        let core = makeCore()
        WMBridge.classResolverOverride = { desktopVerbBridgeClasses[$0] }
        defer { teardown() }
        track(core, 7, in: "2")
        core.state.markPocketWindow(WindowID(7))
        core.state.pocketWindow(WindowID(7))
        core.state.apply(
            .windowDestroyed(WindowID(7), wasMinimized: false)
        )
        park(core)
        core.state.rememberedSpaces[WindowID(7)] = nil
        core.jump(to: .window(WindowID(7)))
        #expect(core.followFocus.owed() == WindowID(7))
        #expect(core.state.isPocketed(WindowID(7)))
    }

    /// Still tracked after the switch, not filed yet.
    @Test("a pocketed window a take-out refuses brings its app forward")
    func jumpActivatesARefusedPocketed() {
        let core = makeCore()
        defer { teardown() }
        track(core, 7, in: "2")
        core.state.markPocketWindow(WindowID(7))
        core.state.pocketWindow(WindowID(7))
        core.windowIsOnShownDesktop = { _ in false }
        var activated: [pid_t] = []
        core.openOrFocus.activate = { activated.append($0) }
        core.jump(to: .window(WindowID(7)))
        #expect(activated == [pid])
    }

    @Test("a minimized window is restored, then its app brought forward")
    func jumpRestores() {
        let core = makeCore()
        defer { teardown() }
        track(core, 4, in: "1")
        var effects = AppliedEffects()
        core.state.applyWindowDestroyed(
            WindowID(4),
            wasMinimized: true,
            effects: &effects
        )
        var calls: [String] = []
        core.openOrFocus.deminiaturize = { calls.append("restore \($1.raw)") }
        core.openOrFocus.activate = { calls.append("activate \($0)") }
        core.jump(to: .window(WindowID(4)))
        #expect(calls == ["restore 4", "activate \(pid)"])
        // An un-minimize is an open: the launch follow is owed.
        #expect(core.launchFollow.owed() == bundle)
    }

    @Test("a hidden app is brought forward")
    func jumpUnhides() {
        let core = makeCore()
        defer { teardown() }
        var activated: [pid_t] = []
        core.openOrFocus.activate = { activated.append($0) }
        core.jump(to: .hiddenApp(300))
        #expect(activated == [300])
    }

    @Test("Move here moves a window into this Space and focuses it")
    func bringTracked() {
        let core = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        track(core, 2, in: "2")
        #expect(core.moveHere(.window(WindowID(2))))
        #expect(core.state.workspaces.space(of: WindowID(2)) == "1")
        #expect(core.state.workspaces.activeSpace == "1")
        #expect(core.state.workspaces.lastFocused == WindowID(2))
    }

    @Test("Move here refuses a full-screen window and moves nothing")
    func bringRefusesFullscreen() {
        let core = makeCore()
        defer { teardown() }
        track(core, 2, in: "2", fullscreen: true)
        #expect(!core.moveHere(.window(WindowID(2))))
        #expect(core.state.workspaces.space(of: WindowID(2)) == "2")
    }

    /// Up on Desktop 2: hopped onto the shown Desktop 1, filed
    /// into the active Space and owed the focus at its arrival.
    @Test("Move here hops an away window over and owes it the focus")
    func bringAway() {
        let core = makeCore()
        defer { teardown() }
        park(core)
        #expect(core.moveHere(.window(WindowID(7))))
        #expect(Bridge.moves.map(\.1) == [10])
        #expect(Bridge.moves.first?.0 == [NSNumber(value: 7)])
        #expect(core.state.rememberedSpaces[WindowID(7)] == .departed("1"))
        #expect(core.jump.owed?.window == WindowID(7))
        #expect(core.followFocus.owed() == nil)
    }

    @Test("without the bridge Move here refuses an away window")
    func bringAwayNoBridge() {
        let core = makeCore(bridge: false)
        defer { teardown() }
        park(core)
        #expect(!core.moveHere(.window(WindowID(7))))
        #expect(Bridge.moves.isEmpty)
        #expect(core.state.rememberedSpaces[WindowID(7)] == .departed("2"))
    }

    private func minimize(_ core: KiwiCore, _ id: UInt32) {
        var effects = AppliedEffects()
        core.state.applyWindowDestroyed(
            WindowID(id),
            wasMinimized: true,
            effects: &effects
        )
    }

    private func arrive(_ core: KiwiCore, _ id: UInt32) {
        core.handle(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(id),
                    pid: pid,
                    appName: "Notes",
                    appBundleID: bundle
                )
            )
        )
    }

    @Test("a full-screen window's app is brought forward")
    func jumpFullscreenActivates() {
        let core = makeCore()
        defer { teardown() }
        track(core, 3, in: "2", fullscreen: true)
        var activated: [pid_t] = []
        core.openOrFocus.activate = { activated.append($0) }
        core.jump(to: .window(WindowID(3)))
        #expect(activated == [pid])
        #expect(core.state.workspaces.activeSpace == "1")
    }

    /// No bridge to reach the Desktop: the app comes forward
    /// rather than the pick doing nothing.
    @Test("an away window that cannot be reached activates its app")
    func jumpAwayFallsBack() {
        let core = makeCore(bridge: false)
        defer { teardown() }
        park(core)
        var activated: [pid_t] = []
        core.openOrFocus.activate = { activated.append($0) }
        core.jump(to: .window(WindowID(7)))
        #expect(activated == [pid])
    }

    @Test("Move here on a hidden app brings it forward")
    func moveHereHiddenApp() {
        let core = makeCore()
        defer { teardown() }
        var activated: [pid_t] = []
        core.openOrFocus.activate = { activated.append($0) }
        #expect(core.moveHere(.hiddenApp(300)))
        #expect(activated == [300])
    }

    /// The hop's arrival pays the focus, with no Space switch.
    @Test("an away window moved here is focused when it arrives")
    func moveHereAwayPaysAtArrival() {
        let core = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        core.state.workspaces.focus(WindowID(1), in: "1")
        park(core)
        #expect(core.moveHere(.window(WindowID(7))))
        arrive(core, 7)
        #expect(core.state.workspaces.space(of: WindowID(7)) == "1")
        #expect(core.state.workspaces.activeSpace == "1")
        #expect(core.state.workspaces.lastFocused == WindowID(7))
    }

    /// The bridge resolves but refuses the move: nothing is owed
    /// and the window's memory stays where it was.
    @Test("a refused hop owes nothing and moves nothing")
    func moveHereAwayRefused() {
        let core = makeCore()
        defer { teardown() }
        WMBridge.classResolverOverride = { name in
            name == "CopyManagedDisplaySpacesOperation"
                ? bridgeClasses[name] : nil
        }
        park(core)
        #expect(!core.moveHere(.window(WindowID(7))))
        #expect(core.jump.owed == nil)
        #expect(core.state.rememberedSpaces[WindowID(7)] == .departed("2"))
    }

    /// A ∞ window already renders here: focused, never moved.
    @Test("Move here focuses a global sticky window in place")
    func moveHereGlobalSticky() {
        let core = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        track(core, 2, in: "2", sticky: .global)
        #expect(core.moveHere(.window(WindowID(2))))
        #expect(core.state.workspaces.space(of: WindowID(2)) == "2")
        #expect(core.state.workspaces.lastFocused == WindowID(2))
    }
}
