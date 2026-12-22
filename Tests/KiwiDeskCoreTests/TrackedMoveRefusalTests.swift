import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// What KiwiHub's Desktops side reads before it moves a window a
/// screen shows: the reason of the verb the move would take, and no
/// pill, since the panel stands over the window. Over the #888
/// fixture: Desktops 1–2 on `UUID-A` (ids 10, 11), 3–4 on `UUID-B`
/// (20, 21), 1 and 3 shown, so 10 is `move_to_space`'s and 11
/// `move_to_desktop`'s. `WMBridge.classResolverOverride` is
/// process-global, so serialized.
@Suite("Overview move refusals of a shown window", .serialized)
@MainActor
struct TrackedMoveRefusalTests {
    private let window = WindowID(7)
    private let pid: pid_t = 900_100

    @MainActor
    private final class Cues {
        var lines: [String] = []
    }

    private func makeCore(bridge: Bool = true) -> (KiwiCore, Cues) {
        LocalizationManager.shared.select("en")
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
        core.desktopMemory.appMove.isAvailable = { false }
        for space: SpaceID in ["1", "2"] {
            core.state.workspaces.ensureSpace(space)
        }
        core.state.workspaces.activate("1")
        add(core, window)
        // Every pill either speaks or logs its reason.
        let cues = Cues()
        core.borders.announceRefusal = { cues.lines.append($0) }
        core.onLog = { line in
            if line.hasSuffix(": w7") { cues.lines.append(line) }
        }
        return (core, cues)
    }

    private func add(_ core: KiwiCore, _ id: WindowID) {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: id,
                    pid: pid,
                    appName: "App",
                    title: "Doc"
                )
            )
        )
    }

    private func teardown() {
        WMBridge.classResolverOverride = nil
        resetAuthorityOverrides()
    }

    private func reason(
        _ core: KiwiCore,
        _ native: UInt64,
        into space: SpaceID?,
        follow: Bool = false
    ) -> OverviewMoveRefusal? {
        core.overviewMoveRefusal(
            window,
            toDesktop: native,
            into: space,
            follow: follow
        )
    }

    @Test("an out pocket window keeps its Desktop, and is sticky there")
    func pocketWindow() {
        let (core, cues) = makeCore()
        defer { teardown() }
        let marked = core.state.markPocketWindow(window)
        #expect(marked)
        for follow in [false, true] {
            #expect(
                reason(core, 11, into: "2", follow: follow) == .pocketWindow
            )
        }
        #expect(reason(core, 11, into: nil) == .pocketWindow)
        #expect(reason(core, 10, into: nil) == .pocketWindow)
        // It is on every Space, so it takes no other one.
        #expect(reason(core, 10, into: "2") == .sticky)
        #expect(cues.lines.isEmpty)
        core.overviewMove(window, into: "2", onDesktop: 10, follow: false)
        #expect(core.state.workspaces.space(of: window) == "1")
        cues.lines = []
        // A shortcut or the CLI still draws the pill.
        #expect(
            core.execute(
                "move_to_desktop",
                args: [.number(2), .null, .number(7)]
            ).error == KiwiCore.outPocketMoveRefusal
        )
        #expect(cues.lines == [PocketRefusal.desktopMoveSentence])
    }

    @Test("a pocketed window goes nowhere")
    func pocketed() {
        let (core, cues) = makeCore()
        defer { teardown() }
        let marked = core.state.markPocketWindow(window)
        #expect(marked)
        core.state.pocketWindow(window)
        #expect(core.state.isPocketed(window))
        #expect(reason(core, 11, into: "2") == .pocketed)
        #expect(reason(core, 10, into: "2") == .pocketed)
        #expect(cues.lines.isEmpty)
    }

    @Test("a full-screen window keeps its Desktop and its Space")
    func fullScreen() {
        let (core, cues) = makeCore()
        defer { teardown() }
        core.state.apply(.windowFullscreenChanged(window, isFullscreen: true))
        #expect(reason(core, 11, into: "2") == .fullScreen)
        #expect(reason(core, 11, into: nil) == .fullScreen)
        #expect(
            reason(core, 10, into: "2") == .fullScreenKeepsSpace(window: "Doc")
        )
        #expect(cues.lines.isEmpty)
        #expect(
            !core.execute("move_to_space", args: [.string("2"), .number(7)])
                .isSuccess
        )
        #expect(cues.lines.count == 1)
    }

    /// `move_to_space` answers success for a sticky window it left
    /// alone, so only the verdict can tell the panel.
    @Test("a sticky window keeps its Space and may change Desktop")
    func sticky() {
        let (core, _) = makeCore()
        defer { teardown() }
        var managed = core.state.windows[window]!
        managed.stickyScope = .global
        core.state.windows.upsert(managed)
        #expect(reason(core, 11, into: "2") == .sticky)
        #expect(reason(core, 10, into: "2") == .sticky)
        #expect(reason(core, 10, into: "2", follow: true) == .sticky)
        #expect(reason(core, 11, into: nil) == nil)
        #expect(core.overviewMove(window, toDesktop: 11))
    }

    @Test("a screen-sticky window may change Space across screens")
    func screenSticky() {
        let (core, _) = makeCore()
        defer { teardown() }
        for id in [1, 2] as [UInt32] {
            let frame = CGRect(x: 0, y: 0, width: 1_600, height: 900)
            core.state.workspaces.upsertDisplay(
                Display(
                    id: DisplayID(id),
                    name: "Screen",
                    frame: frame,
                    visibleFrame: frame
                )
            )
        }
        core.state.workspaces.assign("1", to: DisplayID(1))
        core.state.workspaces.assign("2", to: DisplayID(1))
        var managed = core.state.windows[window]!
        managed.stickyScope = .display
        core.state.windows.upsert(managed)
        #expect(reason(core, 10, into: "2") == .sticky)
        #expect(reason(core, 11, into: "2") == .sticky)
        core.state.workspaces.assign("2", to: DisplayID(2))
        #expect(reason(core, 10, into: "2") == nil)
    }

    @Test("an app with two windows still moves between Spaces")
    func severalWindows() {
        let (core, cues) = makeCore(bridge: false)
        defer { teardown() }
        core.desktopMemory.appMove.isAvailable = { true }
        core.desktopMemory.appMove.listed = { _ in [] }
        add(core, WindowID(8))
        #expect(reason(core, 11, into: "2") == .severalWindows)
        #expect(reason(core, 11, into: nil) == .severalWindows)
        #expect(reason(core, 10, into: "2") == nil)
        #expect(
            core.overviewMove(window, into: "2", onDesktop: 10, follow: false)
        )
        #expect(cues.lines.isEmpty)
    }

    @Test("a window in the Space already says so, save on a follow")
    func alreadyThere() {
        let (core, cues) = makeCore()
        defer { teardown() }
        #expect(reason(core, 10, into: "1") == .alreadyIn(window: "Doc"))
        #expect(
            reason(core, 10, into: "1", follow: true)
                == .alreadyIn(window: "Doc")
        )
        core.state.workspaces.activate("2")
        // That follow goes there with it.
        #expect(reason(core, 10, into: "1", follow: true) == nil)
        #expect(cues.lines.isEmpty)
    }

    @Test("a Desktop nothing can reach is named, a Space is not")
    func desktopItself() {
        let (core, _) = makeCore(bridge: false)
        defer { teardown() }
        #expect(reason(core, 11, into: "2") == .noDesktopBridge)
        #expect(reason(core, 11, into: nil) == .noDesktopBridge)
        #expect(reason(core, 10, into: "2") == nil)
        WMBridge.classResolverOverride = { desktopVerbBridgeClasses[$0] }
        #expect(reason(core, 99, into: "2") == .unreachable)
        #expect(reason(core, 11, into: "2") == nil)
    }
}
