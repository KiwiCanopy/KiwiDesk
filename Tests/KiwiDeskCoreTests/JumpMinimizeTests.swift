import AppKit
import Testing

@testable import KiwiDeskCore

/// ⌘M of KiwiHub and the Space overview in Core, and the verbs for
/// what their keys do (#4528).
@Suite("Minimize, and the keys' verbs (#4528)", .serialized)
@MainActor
struct JumpMinimizeTests {
    private static let pid: pid_t = 900_101
    private static let bundle = "app.test.notes"
    private static let window = JumpActTarget.window(WindowID(1), pid: pid)
    private static let parked = JumpActTarget.minimizedWindow(
        WindowID(1),
        pid: pid
    )

    private final class Calls {
        var made: [String] = []
        var hasButton = true
    }

    private func makeCore(
        _ calls: Calls = Calls(),
        _ change: (inout ManagedWindow) -> Void = { _ in }
    ) -> KiwiCore {
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        pinTwoDisplays(core)
        core.state.workspaces.ensureSpace(SpaceID("1"))
        core.state.workspaces.activate("1")
        var window = ManagedWindow(
            id: WindowID(1),
            pid: Self.pid,
            appName: "Notes",
            appBundleID: Self.bundle
        )
        change(&window)
        core.state.apply(.windowCreated(window))
        core.state.workspaces.add(WindowID(1), to: SpaceID("1"))
        core.eventLoop.elements[Self.pid] = [
            WindowID(1): AXUIElementCreateApplication(Self.pid)
        ]
        core.eventLoop.appIsHidden = { _ in false }
        core.openOrFocus.runningAppPID = {
            $0 == Self.bundle ? Self.pid : nil
        }
        core.openOrFocus.deminiaturize = {
            calls.made.append("back \($0) \($1.raw)")
        }
        core.shelves.contextMenus.terminateApp = {
            calls.made.append("quit \($0)")
        }
        core.windowActions.setHidden = {
            calls.made.append("\($1 ? "hide" : "show") \($0)")
        }
        core.windowActions.minimize = { _, done in
            calls.made.append("minimize")
            done(calls.hasButton)
        }
        core.windowActions.minimizeOwn = { id, _ in
            calls.made.append("own \(id.raw)")
        }
        return core
    }

    @Test("the key minimizes, and brings a minimized window back")
    func both() {
        let calls = Calls()
        let core = makeCore(calls)
        var refused = 0
        core.jumpMinimize(Self.window) { refused += 1 }
        core.jumpMinimize(Self.parked) { refused += 1 }
        #expect(calls.made == ["minimize", "back 900101 1"])
        #expect(refused == 0)
        calls.hasButton = false
        core.jumpMinimize(Self.window) { refused += 1 }
        #expect(refused == 1)
        // Our own window goes through AppKit, never our AX tree.
        core.jumpMinimize(.window(WindowID(9), pid: getpid())) {}
        #expect(calls.made.last == "own 9")
        core.windowActions.unminimizeOwn = {
            calls.made.append("own back \($0.raw)")
        }
        core.jumpMinimize(.minimizedWindow(WindowID(9), pid: getpid())) {}
        #expect(calls.made.last == "own back 9")
    }

    @Test("what cannot be minimized names why")
    func refusals() {
        let core = makeCore()
        #expect(core.jumpActRefusal(.minimize, on: Self.window) == nil)
        #expect(core.jumpActRefusal(.minimize, on: Self.parked) == nil)
        #expect(
            core.jumpActRefusal(.minimize, on: .hiddenApp(Self.pid))
                == .appHidden
        )
        #expect(
            core.jumpActRefusal(.minimize, on: .process(Self.pid))
                == .noWindows
        )
        core.state.awayWindows[WindowID(2)] = AwayWindow(
            id: WindowID(2),
            pid: Self.pid,
            appName: "Notes",
            appBundleID: nil,
            title: "",
            nativeSpace: 11
        )
        #expect(
            core.jumpActRefusal(
                .minimize,
                on: .window(WindowID(2), pid: Self.pid)
            ) == .minimizeOtherDesktop
        )
        let full = makeCore { $0.isFullscreen = true }
        // Its own macOS Space is often not the one shown.
        full.windowIsOnShownDesktop = { _ in false }
        #expect(full.jumpActRefusal(.minimize, on: Self.window) == .fullScreen)
    }

    @Test("a minimized window out of reach is not offered back")
    func parkedOutOfReach() {
        let calls = Calls()
        let core = makeCore(calls)
        core.state.apply(.windowDestroyed(WindowID(1), wasMinimized: true))
        let back = { core.execute("unminimize_window", args: [.number(1)]) }
        core.windowIsOnShownDesktop = { _ in false }
        #expect(
            core.jumpActRefusal(.minimize, on: Self.parked)
                == .restoreOtherDesktop
        )
        #expect(
            back().error == "go to the window's Desktop to bring it back"
        )
        core.eventLoop.appIsHidden = { _ in true }
        #expect(
            core.jumpActRefusal(.minimize, on: Self.parked) == .appHidden
        )
        #expect(back().error == "Notes is hidden")
        #expect(calls.made.isEmpty)
    }

    @Test("a target minimized or gone since the list was read is none")
    func stands() {
        let core = makeCore()
        #expect(core.jumpActStands(.minimize, on: Self.window))
        #expect(!core.jumpActStands(.minimize, on: Self.parked))
        core.state.apply(.windowDestroyed(WindowID(1), wasMinimized: true))
        #expect(!core.jumpActStands(.minimize, on: Self.window))
        #expect(core.jumpActStands(.minimize, on: Self.parked))
        #expect(core.jumpActStands(.close, on: Self.window))
        let gone = JumpActTarget.window(WindowID(7), pid: Self.pid)
        #expect(!core.jumpActStands(.minimize, on: gone))
        #expect(!core.jumpActStands(.close, on: gone))
        #expect(core.jumpActStands(.quit, on: gone))
    }

    @Test("close_window reaches a minimized window and one away")
    func closeRecorded() {
        let calls = Calls()
        let core = makeCore(calls)
        core.windowActions.closeUntracked = { pid, id, _ in
            calls.made.append("close \(pid) \(id.raw)")
        }
        core.state.apply(.windowDestroyed(WindowID(1), wasMinimized: true))
        // A minimized window's element goes with it.
        core.eventLoop.elements[Self.pid] = [:]
        #expect(core.execute("close_window", args: [.number(1)]).isSuccess)
        #expect(calls.made == ["close 900101 1"])
        // No element was kept of it: only its Desktop can close it.
        core.state.awayWindows[WindowID(2)] = AwayWindow(
            id: WindowID(2),
            pid: Self.pid,
            appName: "Notes",
            appBundleID: nil,
            title: "",
            nativeSpace: 11
        )
        #expect(
            core.execute("close_window", args: [.number(2)]).error
                == "go to the window's Desktop to close it"
        )
        #expect(calls.made.count == 1)
        // Closed from the Dock meanwhile: its record is all that is left.
        core.jump.knownWindows = { [] }
        for verb in ["close_window", "minimize_window", "unminimize_window"] {
            #expect(
                core.execute(verb, args: [.number(1)]).error
                    == "unknown window: 1"
            )
        }
        #expect(calls.made.count == 1)
    }

    @Test("it lands once the window left, and once it is back")
    func landing() {
        let core = makeCore()
        #expect(!core.jumpActLanded(.minimize, on: Self.window))
        #expect(core.jumpActLanded(.minimize, on: Self.parked))
        core.state.apply(.windowDestroyed(WindowID(1), wasMinimized: true))
        #expect(core.jumpActLanded(.minimize, on: Self.window))
        #expect(!core.jumpActLanded(.minimize, on: Self.parked))
    }

    @Test("the verbs minimize a window and bring it back")
    func windowVerbs() {
        let calls = Calls()
        let core = makeCore(calls)
        #expect(core.execute("minimize_window", args: [.number(1)]).isSuccess)
        // Nothing to bring back: a window in view is left alone.
        #expect(
            core.execute("unminimize_window", args: [.number(1)]).isSuccess
        )
        #expect(calls.made == ["minimize"])
        core.state.apply(.windowDestroyed(WindowID(1), wasMinimized: true))
        #expect(core.execute("minimize_window", args: [.number(1)]).isSuccess)
        #expect(calls.made == ["minimize"])
        #expect(
            core.execute("unminimize_window", args: [.number(1)]).isSuccess
        )
        #expect(calls.made == ["minimize", "back 900101 1"])
        #expect(
            core.execute("unminimize_window").error == "expected window id"
        )
        // Tracked for a beat after the switch away.
        let away = makeCore(calls)
        away.windowIsOnShownDesktop = { _ in false }
        #expect(
            away.execute("minimize_window", args: [.number(1)]).error
                == "go to the window's Desktop to minimize it"
        )
        #expect(calls.made.count == 2)
        let full = makeCore { $0.isFullscreen = true }
        #expect(
            full.execute("minimize_window", args: [.number(1)]).error
                == "a full-screen window cannot be minimized"
        )
    }

    @Test("the app verbs quit, hide and show, each once")
    func appVerbs() {
        let calls = Calls()
        let core = makeCore(calls)
        let app: [JSONValue] = [.string("App.Test.Notes")]
        #expect(core.execute("unhide_app", args: app).isSuccess)
        #expect(calls.made.isEmpty)
        #expect(core.execute("hide_app", args: app).isSuccess)
        core.eventLoop.appIsHidden = { _ in true }
        #expect(core.execute("hide_app", args: app).isSuccess)
        #expect(core.execute("unhide_app", args: app).isSuccess)
        #expect(core.execute("quit_app", args: app).isSuccess)
        #expect(
            calls.made == ["hide 900101", "show 900101", "quit 900101"]
        )
        // No id ends nothing: KiwiDesk's own quit is another verb.
        #expect(
            core.execute("quit_app").error == "expected app bundle id"
        )
        #expect(
            core.execute("quit_app", args: [.string("app.gone")]).error
                == "app.gone is not open"
        )
    }

    @Test("the app verbs refuse KiwiDesk, and a quit Finder")
    func appVerbsRefuse() {
        let calls = Calls()
        let core = makeCore(calls)
        let app: [JSONValue] = [.string("app.own")]
        core.openOrFocus.runningAppPID = { _ in getpid() }
        #expect(
            core.execute("quit_app", args: app).error
                == "quit_kiwidesk quits KiwiDesk"
        )
        #expect(
            core.execute("hide_app", args: app).error
                == "KiwiDesk cannot be hidden"
        )
        core.openOrFocus.runningAppPID = { _ in Self.pid }
        core.eventLoop.processIdentity.note(
            RunningApp(
                pid: Self.pid,
                activationPolicy: .regular,
                ref: AppRef(bundleID: "com.apple.finder", name: "Finder"),
                isHidden: false
            )
        )
        #expect(
            core.execute("quit_app", args: app).error == "Finder stays open"
        )
        #expect(calls.made.isEmpty)
    }

    @Test("a minimized row's target says so")
    func target() {
        func entry(_ status: JumpEntry.Status) -> JumpActTarget {
            JumpActTarget(
                JumpEntry(
                    target: .window(WindowID(1)),
                    pid: Self.pid,
                    app: "Notes",
                    title: "",
                    space: nil,
                    spaceIcon: nil,
                    status: status
                )
            )
        }
        #expect(entry(.minimized) == Self.parked)
        #expect(entry(.shown) == Self.window)
    }
}
