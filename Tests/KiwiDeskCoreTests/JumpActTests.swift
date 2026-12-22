import AppKit
import Testing

@testable import KiwiDeskCore

/// KiwiHub's ⌘Q, ⌘H and ⌘W in Core (#3951): what each refuses, the
/// one seam each acts through, and when it counts as landed. The
/// topology is `JumpListTests`'.
@Suite("KiwiHub quit, hide and close (#3951)", .serialized)
@MainActor
struct JumpActTests {
    private static let pid: pid_t = 900_100
    private static let window = JumpActTarget.window(WindowID(1), pid: pid)

    private final class Calls { var made: [String] = [] }

    private func makeCore(_ calls: Calls = Calls()) -> KiwiCore {
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        pinTwoDisplays(core)
        core.state.workspaces.ensureSpace(SpaceID("1"))
        core.state.workspaces.activate("1")
        let window = ManagedWindow(
            id: WindowID(1),
            pid: Self.pid,
            appName: "Notes",
            appBundleID: "app.test.notes"
        )
        core.state.apply(.windowCreated(window))
        core.state.workspaces.add(WindowID(1), to: SpaceID("1"))
        core.eventLoop.appIsHidden = { _ in false }
        core.shelves.contextMenus.terminateApp = {
            calls.made.append("quit \($0)")
        }
        core.windowActions.setHidden = {
            calls.made.append("\($1 ? "hide" : "show") \($0)")
        }
        core.windowActions.closeUntracked = { pid, id, done in
            calls.made.append("close \(pid) \(id.raw)")
            done(false)
        }
        core.windowActions.closeOwn = { id, _ in
            calls.made.append("own \(id.raw)")
        }
        return core
    }

    @Test("each act takes its one seam, and ⌘H shows a hidden app")
    func actsThroughTheSeams() {
        let calls = Calls()
        let core = makeCore(calls)
        defer { resetAuthorityOverrides() }
        var refused = 0
        core.jumpQuit(Self.window)
        core.jumpHide(Self.window)
        core.jumpHide(.hiddenApp(Self.pid))
        core.jumpClose(Self.window) { refused += 1 }
        #expect(
            calls.made == [
                "quit 900100", "hide 900100", "show 900100",
                "close 900100 1",
            ]
        )
        // The seam answered that no close button was pressed.
        #expect(refused == 1)
    }

    @Test("KiwiDesk and Finder refuse what must not happen to them")
    func ownAndFinder() {
        let calls = Calls()
        let core = makeCore(calls)
        defer { resetAuthorityOverrides() }
        let own = JumpActTarget.window(WindowID(9), pid: getpid())
        #expect(core.jumpActRefusal(.quit, on: own) == .quitKiwiDesk)
        #expect(core.jumpActRefusal(.hide, on: own) == .hideKiwiDesk)
        core.jumpQuit(own)
        core.jumpHide(own)
        #expect(calls.made.isEmpty)
        // Our own window closes through AppKit, never our AX tree.
        core.jumpClose(own) {}
        #expect(calls.made == ["own 9"])
        core.eventLoop.processIdentity.note(
            RunningApp(
                pid: Self.pid,
                activationPolicy: .regular,
                ref: AppRef(bundleID: "com.apple.finder", name: "Finder"),
                isHidden: false
            )
        )
        #expect(core.jumpActRefusal(.quit, on: Self.window) == .finder)
        #expect(core.jumpActRefusal(.hide, on: Self.window) == nil)
    }

    @Test("a target with no window, or none to reach, names why")
    func refusals() {
        let core = makeCore()
        defer { resetAuthorityOverrides() }
        let hidden = JumpActTarget.hiddenApp(Self.pid)
        #expect(core.jumpActRefusal(.close, on: hidden) == .appHidden)
        #expect(core.jumpActRefusal(.hide, on: hidden) == nil)
        let tile = JumpActTarget.process(Self.pid)
        #expect(core.jumpActRefusal(.close, on: tile) == .noWindows)
        #expect(core.jumpActRefusal(.quit, on: tile) == nil)
        core.openOrFocus.runningAppPID = { _ in Self.pid }
        let app = JumpActTarget.app("app.test.Notes")
        #expect(core.jumpActRefusal(.hide, on: app) == .noWindows)
        #expect(core.jumpActRefusal(.close, on: app) == .noWindows)
        #expect(core.jumpActRefusal(.quit, on: app) == nil)
        core.openOrFocus.runningAppPID = { _ in nil }
        #expect(core.jumpActRefusal(.quit, on: app) == .notOpen)
        core.eventLoop.processIdentity.runs = { _ in false }
        for act in JumpAct.allCases {
            #expect(core.jumpActRefusal(act, on: Self.window) == .notOpen)
        }
    }

    /// The list is read from state, which follows the process.
    @Test("an act lands once the process and its windows agree")
    func landing() {
        let core = makeCore()
        defer { resetAuthorityOverrides() }
        let hidden = JumpActTarget.hiddenApp(Self.pid)
        core.eventLoop.processIdentity.runs = { _ in false }
        core.eventLoop.appIsHidden = { _ in true }
        #expect(!core.jumpActLanded(.quit, on: Self.window))
        #expect(!core.jumpActLanded(.hide, on: Self.window))
        #expect(!core.jumpActLanded(.close, on: Self.window))
        #expect(!core.jumpActLanded(.hide, on: hidden))
        core.state.apply(.windowDestroyed(WindowID(1), wasMinimized: false))
        #expect(core.jumpActLanded(.quit, on: Self.window))
        #expect(core.jumpActLanded(.hide, on: Self.window))
        #expect(core.jumpActLanded(.close, on: Self.window))
        // Its row on another Desktop outlives the process a beat.
        core.state.awayWindows[WindowID(2)] = AwayWindow(
            id: WindowID(2),
            pid: Self.pid,
            appName: "Notes",
            appBundleID: nil,
            title: "",
            nativeSpace: 11
        )
        #expect(!core.jumpActLanded(.quit, on: Self.window))
        core.state.awayWindows = [:]
        core.eventLoop.processIdentity.runs = { _ in true }
        core.eventLoop.appIsHidden = { _ in false }
        #expect(!core.jumpActLanded(.quit, on: Self.window))
        #expect(!core.jumpActLanded(.hide, on: Self.window))
    }
}
