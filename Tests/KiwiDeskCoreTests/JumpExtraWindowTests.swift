import AppKit
import Testing

@testable import KiwiDeskCore

/// Picture-in-picture and other extra windows ride along in Jump to
/// window's rows for a query alone (#4525): no strip tile, never the
/// last-used window, and Move here and Swap here refuse them.
@Suite("Jump to window finds extra windows by typing (#4525)", .serialized)
@MainActor
struct JumpExtraWindowTests {
    private final class Recorder {
        var logs: [String] = []
    }

    private func makeCore() -> KiwiCore {
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        pinTwoDisplays(core)
        core.eventLoop.runningApplications = { [] }
        for space in ["1", "2"] {
            core.state.workspaces.ensureSpace(SpaceID(space))
        }
        core.state.workspaces.activate("1")
        return core
    }

    private func track(
        _ core: KiwiCore,
        _ id: UInt32,
        pid: pid_t = 100,
        title: String,
        in space: String = "1",
        overlay: Bool = false,
        subrole: String? = kAXStandardWindowSubrole
    ) {
        let window = ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Zen",
            appBundleID: "app.test.zen",
            title: title,
            isFloating: overlay,
            isTransientOverlay: overlay,
            subrole: subrole
        )
        core.state.windows.upsert(window)
        core.state.workspaces.add(WindowID(id), to: SpaceID(space))
    }

    private func row(_ core: KiwiCore, _ id: UInt32) -> JumpEntry? {
        core.jumpEntries().first { $0.target == .window(WindowID(id)) }
    }

    @Test("a titled standard overlay needs a query; a popup has no row")
    func onlyExtraWindows() {
        let core = makeCore()
        track(core, 1, title: "Video", overlay: true)
        track(core, 2, title: "", overlay: true)
        track(core, 3, title: "Menu", overlay: true, subrole: "AXUnknown")
        track(core, 4, title: "Panel", overlay: true, subrole: nil)
        track(core, 5, title: "Page")
        #expect(row(core, 1)?.needsQuery == true)
        #expect(row(core, 1)?.isExtra == true)
        #expect(row(core, 1)?.isFloating == true)
        #expect(row(core, 1)?.space == "1")
        for id in [2, 3, 4] as [UInt32] { #expect(row(core, id) == nil) }
        #expect(row(core, 5)?.needsQuery == false)
        #expect(row(core, 5)?.isExtra == false)
    }

    @Test("typing finds it by title and app, the open list never")
    func foundByTyping() {
        let core = makeCore()
        track(core, 1, title: "Picture-in-Picture", overlay: true)
        track(core, 2, title: "Page")
        core.state.stampFocusRecency(WindowID(1))
        let rows = core.jumpEntries()
        func ids(_ query: String) -> [JumpEntry.Target] {
            JumpSearch.matches(rows, query: query).map(\.entry.target)
        }
        #expect(ids("") == [.window(WindowID(2))])
        #expect(ids("pic") == [.window(WindowID(1))])
        // After the normal windows, however recent.
        #expect(ids("zen") == [.window(WindowID(2)), .window(WindowID(1))])
    }

    @Test("it gives its app no tile and is never the last-used window")
    func outsideTheStrip() {
        let core = makeCore()
        track(core, 1, pid: 900_001, title: "Video", overlay: true)
        track(core, 2, pid: 900_002, title: "Page")
        core.state.stampFocusRecency(WindowID(2))
        core.state.stampFocusRecency(WindowID(1))
        core.frontmostPIDProvider = { 1 }
        let snapshot = core.jumpSnapshot()
        #expect(snapshot.entries.count == 2)
        #expect(snapshot.apps.map(\.pid) == [900_002])
        #expect(snapshot.lastUsed == .window(WindowID(2)))
    }

    /// ui-designer, 2026-12-31: the user may want a real window.
    @Test("an app with nothing else keeps its Applications row")
    func applicationsRowStays() {
        let core = makeCore()
        let app = RunningApp(
            pid: 900_001,
            activationPolicy: .regular,
            ref: AppRef(bundleID: "app.test.zen", name: "Zen"),
            isHidden: false
        )
        core.eventLoop.runningApplications = { [app] }
        track(core, 1, pid: 900_001, title: "Video", overlay: true)
        let alone = core.jumpSnapshot().running.first
        #expect(alone?.listed == false)
        #expect(alone?.hasExtraWindow == true)
        track(core, 2, pid: 900_001, title: "Page")
        #expect(core.jumpSnapshot().running.first?.listed == true)
    }

    /// Either flag alone keeps a row from being the last-used one.
    @Test("a row on a query and an extra row are each never last used")
    func lastUsedAsksBoth() {
        let core = makeCore()
        for id in [1, 2] as [UInt32] {
            track(core, id, title: "Page")
            core.state.stampFocusRecency(WindowID(id))
        }
        func rows(extra: Bool, needsQuery: Bool) -> [JumpEntry] {
            [
                JumpEntry(
                    target: .window(WindowID(1)),
                    pid: 1,
                    app: "A",
                    title: "",
                    space: nil,
                    spaceIcon: nil,
                    status: .shown
                ),
                JumpEntry(
                    target: .window(WindowID(2)),
                    pid: 2,
                    app: "B",
                    title: "",
                    space: nil,
                    spaceIcon: nil,
                    status: .shown,
                    isExtra: extra,
                    needsQuery: needsQuery
                ),
            ]
        }
        func last(extra: Bool, needsQuery: Bool) -> JumpEntry.Target? {
            core.jumpLastUsed(in: rows(extra: extra, needsQuery: needsQuery))
        }
        // The control: neither flag, so the newer one wins.
        #expect(
            last(extra: false, needsQuery: false) == .window(WindowID(2))
        )
        #expect(
            last(extra: true, needsQuery: false) == .window(WindowID(1))
        )
        #expect(
            last(extra: false, needsQuery: true) == .window(WindowID(1))
        )
    }

    /// Put away by the user, so it is listed as it always was; it
    /// still moves and swaps nowhere.
    @Test("a minimized one is listed at rest and refuses both moves")
    func minimizedOne() {
        let core = makeCore()
        let recorder = Recorder()
        core.onLog = { recorder.logs.append($0) }
        core.jump.knownWindows = { nil }
        track(core, 2, pid: 900_002, title: "Page")
        core.state.workspaces.focus(WindowID(2), in: "1")
        track(core, 1, pid: 900_001, title: "Video", overlay: true)
        core.state.rememberMinimized(WindowID(1))
        core.state.windows.remove(WindowID(1))
        core.state.workspaces.remove(WindowID(1))
        let target = JumpEntry.Target.window(WindowID(1))
        let entry = row(core, 1)
        #expect(entry?.status == .minimized)
        #expect(entry?.isExtra == true)
        #expect(entry?.needsQuery == false)
        #expect(entry?.moveBlock == .extraWindow)
        #expect(entry?.movesHere == false)
        #expect(entry?.swapBlock == .floating)
        #expect(core.moveHereRefusal(target) == .extraWindow)
        #expect(core.swapRefusal(target) == .floating)
        #expect(!core.moveHere(target))
        #expect(core.jump.owed == nil)
        let reason = WindowActionRefusal.cannotMoveHere(window: "").logReason
        #expect(recorder.logs.contains { $0.contains(reason) })
    }

    @Test("a hidden app's Move here files no extra window")
    func hiddenAppLeavesIt() {
        for overlay in [false, true] {
            let core = makeCore()
            core.openOrFocus.activate = { _ in }
            core.moveHere(.hiddenApp(100))
            track(core, 1, title: "Video", in: "2", overlay: overlay)
            let filed = core.payHiddenAppMove(focused: WindowID(1))
            #expect(filed == !overlay)
            #expect(
                core.state.workspaces.space(of: WindowID(1))
                    == (overlay ? "2" : "1")
            )
        }
    }

    @Test("the Desktops side moves none, as its Move here")
    func overviewRefuses() {
        let core = makeCore()
        track(core, 1, title: "Video", overlay: true)
        track(core, 2, title: "Page")
        func refusal(_ id: UInt32) -> OverviewMoveRefusal? {
            core.overviewMoveRefusal(WindowID(id), into: "2", follow: false)
        }
        #expect(refusal(1) == .extraWindow)
        #expect(refusal(2) == nil)
    }

    @Test("⌘H hides its app from the Applications row, ⌘W says why not")
    func applicationsRowActs() {
        let core = makeCore()
        core.openOrFocus.runningAppPID = { _ in 900_001 }
        let target = JumpActTarget.app("app.test.zen")
        #expect(core.jumpActRefusal(.hide, on: target) == .noWindows)
        #expect(core.jumpActRefusal(.close, on: target) == .noWindows)
        track(core, 1, pid: 900_001, title: "Video", overlay: true)
        #expect(core.jumpActRefusal(.hide, on: target) == nil)
        #expect(core.jumpActRefusal(.close, on: target) == .noCloseButton)
    }

    @Test("Move here refuses it, in the row, at the press and in the verb")
    func moveHereRefuses() {
        let core = makeCore()
        let recorder = Recorder()
        core.onLog = { recorder.logs.append($0) }
        track(core, 1, title: "Video", in: "2", overlay: true)
        let target = JumpEntry.Target.window(WindowID(1))
        #expect(row(core, 1)?.moveBlock == .extraWindow)
        #expect(row(core, 1)?.movesHere == false)
        #expect(core.moveHereRefusal(target) == .extraWindow)
        #expect(!core.moveHere(target))
        #expect(core.state.workspaces.space(of: WindowID(1)) == "2")
        let reason = WindowActionRefusal.cannotMoveHere(window: "").logReason
        #expect(recorder.logs.contains { $0.contains(reason) })
    }

    @Test("Swap here refuses it, in the row, at the press and in the verb")
    func swapHereRefuses() throws {
        let core = makeCore()
        let recorder = Recorder()
        core.onLog = { recorder.logs.append($0) }
        // Mine is a tiled window: any other float would trade (#2887).
        track(core, 2, pid: getpid(), title: "Page")
        core.state.workspaces.focus(WindowID(2), in: "1")
        track(core, 1, pid: getpid(), title: "Video", in: "2", overlay: true)
        let observer = try #require(AXApplicationObserver(pid: getpid()))
        core.eventLoop.observers[getpid()] = observer
        core.frontmostPIDProvider = { getpid() }
        let target = JumpEntry.Target.window(WindowID(1))
        #expect(row(core, 1)?.swapBlock == .floating)
        #expect(core.swapRefusal(target) == .floating)
        core.swapHere(target)
        #expect(core.state.workspaces.space(of: WindowID(1)) == "2")
        #expect(core.state.workspaces.space(of: WindowID(2)) == "1")
        #expect(core.state.windows[WindowID(1)]?.isFloating == true)
        let reason = WindowActionRefusal.cannotSwapFloating.logReason
        #expect(recorder.logs.contains { $0.contains(reason) })
    }
}

/// Which real windows count (#4525): the recorded picture-in-picture
/// and mini-player windows and other titled standard ones, and none
/// of the recorded menus or popups. A new name here is a window
/// typing now finds; read its dump before listing it.
@Suite("Extra windows in the AX dump corpus (#4525)")
struct ExtraWindowCorpusTests {
    static let expected: Set<String> = [
        // Picture-in-picture and mini players.
        "brave_pip", "chrome_pip", "firefox_pip", "microsoft_edge_pip",
        "spotify_miniplayer", "zen_browser_pip",
        // Other extra windows with a title of their own.
        "1password_large_type_window", "1password_mini_window",
        "codex_pet_window", "ghostty_config_error", "macos_join_network",
        "nomachine_session_2", "nomachine_welcome_window_2",
        "outlook_reminder", "steam_1", "zebar",
    ]

    @Test("the corpus's extra windows are the listed ones")
    func listed() throws {
        var extra: Set<String> = []
        for dump in try AXDumpCorpusTests.corpus() {
            guard let verdict = dump.verdict.detection,
                dump.verdict.admission == .kept
            else { continue }
            let window = ManagedWindow(
                id: WindowID(1),
                pid: AXDump.foreignPID,
                appName: "",
                title: dump.title,
                isTransientOverlay: EventLoop.isOverlay(
                    verdict,
                    ownProcess: false,
                    structural: false
                ),
                subrole: dump.subrole
            )
            if window.isExtraWindow { extra.insert(dump.name) }
        }
        #expect(extra == Self.expected)
    }
}
