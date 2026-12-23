import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// What KiwiHub's Desktops side reads before it moves a window a
/// screen shows: `move_to_space`'s own reason, and no pill, since the
/// panel stands over the window.
@Suite("Overview move refusals of a shown window", .serialized)
@MainActor
struct OverviewMoveRefusalTests {
    private let window = WindowID(7)
    private let pid: pid_t = 900_100

    @MainActor
    private final class Cues {
        var lines: [String] = []
    }

    private func makeCore() -> (KiwiCore, Cues) {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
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

    private func reason(
        _ core: KiwiCore,
        into space: SpaceID,
        follow: Bool = false
    ) -> OverviewMoveRefusal? {
        core.overviewMoveRefusal(window, into: space, follow: follow)
    }

    @Test("an out pocket window keeps every Space, as a sticky one")
    func pocketWindow() {
        let (core, cues) = makeCore()
        let marked = core.state.markPocketWindow(window)
        #expect(marked)
        for follow in [false, true] {
            #expect(reason(core, into: "2", follow: follow) == .sticky)
        }
        #expect(cues.lines.isEmpty)
        core.overviewMove(window, into: "2", follow: false)
        #expect(core.state.workspaces.space(of: window) == "1")
    }

    @Test("a pocketed window goes nowhere")
    func pocketed() {
        let (core, cues) = makeCore()
        let marked = core.state.markPocketWindow(window)
        #expect(marked)
        core.state.pocketWindow(window)
        #expect(core.state.isPocketed(window))
        #expect(reason(core, into: "2") == .pocketed)
        #expect(cues.lines.isEmpty)
    }

    @Test("a full-screen window keeps its Space")
    func fullScreen() {
        let (core, cues) = makeCore()
        core.state.apply(.windowFullscreenChanged(window, isFullscreen: true))
        #expect(
            reason(core, into: "2") == .fullScreenKeepsSpace(window: "Doc")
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
    @Test("a sticky window keeps its Space")
    func sticky() {
        let (core, _) = makeCore()
        var managed = core.state.windows[window]!
        managed.stickyScope = .global
        core.state.windows.upsert(managed)
        #expect(reason(core, into: "2") == .sticky)
        #expect(reason(core, into: "2", follow: true) == .sticky)
    }

    /// Unsticking it would not bring it here, so its Desktop is the
    /// reason (#4233).
    @Test("a sticky window on another Desktop names the Desktop")
    func stickyElsewhere() {
        let (core, _) = makeCore()
        var managed = core.state.windows[window]!
        managed.stickyScope = .global
        core.state.windows.upsert(managed)
        core.windowIsOnShownDesktop = { _ in false }
        #expect(reason(core, into: "2") == .onAnotherDesktop)
    }

    @Test("a screen-sticky window may change Space across screens")
    func screenSticky() {
        let (core, _) = makeCore()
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
        #expect(reason(core, into: "2") == .sticky)
        core.state.workspaces.assign("2", to: DisplayID(2))
        #expect(reason(core, into: "2") == nil)
    }

    @Test("an app with two windows still moves between Spaces")
    func severalWindows() {
        let (core, cues) = makeCore()
        add(core, WindowID(8))
        #expect(reason(core, into: "2") == nil)
        #expect(core.overviewMove(window, into: "2", follow: false))
        #expect(cues.lines.isEmpty)
    }

    @Test("a window in the Space already says so, save on a follow")
    func alreadyThere() {
        let (core, cues) = makeCore()
        #expect(reason(core, into: "1") == .alreadyIn(window: "Doc"))
        #expect(
            reason(core, into: "1", follow: true)
                == .alreadyIn(window: "Doc")
        )
        core.state.workspaces.activate("2")
        // That follow goes there with it.
        #expect(reason(core, into: "1", follow: true) == nil)
        #expect(cues.lines.isEmpty)
    }
}
