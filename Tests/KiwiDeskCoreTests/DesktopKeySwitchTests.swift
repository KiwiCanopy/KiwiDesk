import Foundation
import Testing

@testable import KiwiDeskCore

/// Where macOS refuses the Desktop bridge, every switch presses
/// macOS's own shortcut instead, and a window move still refuses
/// (#3931). The bridge is absent throughout, so a recorded press is
/// the only way any of these can succeed.
///
/// `WMBridge.classResolverOverride` is process-global, so the bodies
/// stay synchronous. The topology is the #888 fixture: Desktops 1–2
/// on `UUID-A` (ids 10, 11), 3–4 on `UUID-B` (ids 20, 21).
@Suite("Desktop switch by key (#3931)", .serialized)
@MainActor
struct DesktopKeySwitchTests {
    private let pid: pid_t = 900_100
    private let bundle = "app.test.safari"

    @MainActor
    private final class Keys {
        var pressed: [Int32] = []
        var key: UInt16 = 18
        /// The shortcut the next post belongs to.
        var lastRead: Int32 = 0
    }

    private func makeCore(available: Bool = true) -> (KiwiCore, Keys) {
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        NativeSpaces.activeSpaceIDOverride = 10
        pinTwoDisplays()
        WMBridge.classResolverOverride = { _ in nil }
        let core = makeTestCore()
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        let keys = Keys()
        let press = core.desktopMemory.keyPress
        press.isAvailable = { available }
        press.read = {
            keys.lastRead = $0
            return .init(isOn: true, key: keys.key, flags: 0)
        }
        press.setOn = { _, _ in true }
        press.post = { _ in
            keys.pressed.append(keys.lastRead)
            return true
        }
        press.after = { _, _ in }
        return (core, keys)
    }

    private func teardown() {
        WMBridge.classResolverOverride = nil
        resetAuthorityOverrides()
    }

    private func park(_ core: KiwiCore, _ id: UInt32, rank: Int) {
        core.state.awayWindows[WindowID(id)] = AwayWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Safari",
            appBundleID: bundle,
            nativeSpace: 11
        )
        core.state.rememberedSpaces[WindowID(id)] = .departed("1")
        core.state.departedSlots[WindowID(id)] = .init(rank: rank)
        let pid = pid
        core.desktopMemory.readCensus = { spaces in
            DesktopCensus(
                hosts: [
                    WindowID(id): .init(space: 11, pid: pid, isUp: true)
                ],
                shown: Set(spaces.filter(\.isCurrent).map(\.id))
            )
        }
    }

    /// Desktop 4 is the second on its screen: macOS counts across
    /// screens, so the fourth shortcut is the one to press.
    @Test("focus_desktop presses the Desktop's own number")
    func focusDesktopPresses() {
        let (core, keys) = makeCore()
        defer { teardown() }
        #expect(!core.canDriveDesktops)
        #expect(core.canSwitchDesktops)
        let before = core.lastDesktopSwitch
        #expect(core.execute("focus_desktop", args: [.number(4)]).isSuccess)
        #expect(keys.pressed == [DesktopKeyPress.hotkeyID(4)])
        #expect(core.lastDesktopSwitch > before)
        #expect(core.deferred.isScheduled(.desktopSwitchVerify))
    }

    @Test("macOS slides itself, so no Desktop cue is owed")
    func owesNoCue() {
        let (core, _) = makeCore()
        defer { teardown() }
        #expect(core.execute("focus_desktop", args: [.number(2)]).isSuccess)
        #expect(core.desktopCue.owed == nil)
    }

    @Test("a shortcut with no keys names itself in the refusal")
    func noKeysRefuses() {
        let (core, keys) = makeCore()
        defer { teardown() }
        keys.key = DesktopKeyPress.Shortcut.noKey
        let response = core.execute("focus_desktop", args: [.number(2)])
        #expect(
            response.error?.contains("Switch to Desktop 2") == true
        )
        #expect(keys.pressed.isEmpty)
        #expect(!core.deferred.isScheduled(.desktopSwitchVerify))
    }

    @Test("with neither route the old refusal stands")
    func neitherRoute() {
        let (core, keys) = makeCore(available: false)
        defer { teardown() }
        #expect(!core.canSwitchDesktops)
        #expect(
            core.execute("focus_desktop", args: [.number(2)]).error
                == "the Desktop bridge is unavailable on this macOS"
        )
        #expect(keys.pressed.isEmpty)
    }

    @Test("a move still refuses, and presses nothing")
    func movesStillRefuse() {
        let (core, keys) = makeCore()
        defer { teardown() }
        for verb in ["move_to_desktop", "move_to_desktop_and_follow"] {
            let response = core.execute(verb, args: [.number(2)])
            #expect(
                response.error
                    == "the Desktop bridge is unavailable on this macOS",
                Comment(rawValue: verb)
            )
        }
        #expect(keys.pressed.isEmpty)
    }

    @Test("the Desktops a shortcut may switch to follow either route")
    func bindable() {
        let (core, _) = makeCore()
        defer { teardown() }
        let snapshot = NativeSpaces.desktopSnapshot()
        #expect(core.bindableDesktops(in: snapshot) == [1, 2, 3, 4])
        core.desktopMemory.keyPress.isAvailable = { false }
        #expect(core.bindableDesktops(in: snapshot).isEmpty)
    }

    @Test("Open or Focus reaches an away window by key")
    func openOrFocusReaches() {
        let (core, keys) = makeCore()
        defer { teardown() }
        core.openOrFocus.runningAppPID = { _ in self.pid }
        core.openOrFocus.census = { _ in
            KiwiCore.AppWindowCensus(visible: 0, minimized: [])
        }
        core.openOrFocus.activate = { _ in
            Issue.record("the reach owns the focus, not an activate")
        }
        core.openOrFocus.openApp = { _, _ in true }
        park(core, 7, rank: 0)
        #expect(
            core.execute("focus_or_spawn", args: [.string(bundle)])
                .isSuccess
        )
        #expect(keys.pressed == [DesktopKeyPress.hotkeyID(2)])
        #expect(core.followFocus.owed() == WindowID(7))
        #expect(core.deferred.isScheduled(.awayReachReap))
    }

    @Test("the app's window cycle reaches an away window by key")
    func cycleReaches() {
        let (core, keys) = makeCore()
        defer { teardown() }
        core.state.windows.upsert(
            ManagedWindow(
                id: WindowID(1),
                pid: pid,
                appName: "Safari",
                appBundleID: bundle
            )
        )
        core.state.workspaces.add(WindowID(1), to: "1")
        core.state.departedSlots[WindowID(1)] = .init(rank: 0)
        core.state.workspaces.focus(WindowID(1), in: "1")
        core.frontmostPIDProvider = { self.pid }
        core.openOrFocus.runningAppPID = { _ in self.pid }
        core.openOrFocus.census = { _ in
            KiwiCore.AppWindowCensus(visible: 1, minimized: [])
        }
        park(core, 2, rank: 1)
        #expect(
            core.execute("focus_or_spawn", args: [.string(bundle)])
                .isSuccess
        )
        #expect(keys.pressed == [DesktopKeyPress.hotkeyID(2)])
        #expect(core.followFocus.owed() == WindowID(2))
    }
}
