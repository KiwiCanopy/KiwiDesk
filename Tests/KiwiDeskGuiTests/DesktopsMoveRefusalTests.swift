import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A move KiwiHub's Desktops side cannot make says why in its footer
/// on every route, and draws nothing on the window behind it.
@Suite("Desktops side: a refused move says why", .serialized)
@MainActor
struct DesktopsMoveRefusalTests {
    private let window = WindowID(1)
    private let away = WindowID(5)
    private let target = DesktopsTarget(space: "9", lastFocused: nil)

    private func makeCore() -> KiwiCore {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.ensureSpace("9")
        core.state.workspaces.activate("1")
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: window, pid: 900_400, appName: "App")
            )
        )
        return core
    }

    /// The footer's words after `action`, and what was cued.
    private func perform(
        _ action: DesktopsAction,
        on core: KiwiCore
    ) -> (footer: String?, cues: [String], reads: Int) {
        var cues: [String] = []
        core.borders.announceRefusal = { cues.append($0) }
        core.onLog = { if $0.hasSuffix(": w1") { cues.append($0) } }
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: 6
        )
        model.desktopsDoors.load = { DesktopsStateTests.overview() }
        model.setScope(.desktops)
        var reads = 0
        model.desktopsDoors.load = {
            reads += 1
            return DesktopsStateTests.overview()
        }
        JumpPanelController(core: core).perform(
            action,
            in: DesktopOverview(screens: [], yours: window),
            model: model
        )
        return (model.desktops?.refusal, cues, reads)
    }

    /// Deleted while KiwiHub is open: the panel stays, and says so.
    @Test("a lineup that is gone")
    func goneLineup() {
        let result = perform(.showLineup("No such"), on: makeCore())
        #expect(result.footer == "This lineup was deleted")
    }

    /// #4472: the lineup went under the open panel, so no window of
    /// the drop moves, where another refusal still moves the rest.
    @Test("a drop whose lineup is gone moves nothing")
    func dropLineupGone() {
        let core = makeCore()
        let other = WindowID(2)
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: other, pid: 900_401, appName: "Other")
            )
        )
        var target = self.target
        target.lineup = "Gone"
        for action in [
            DesktopsAction.drop([window, other], target, follow: true),
            .drop([window], target, follow: true),
            .moveYours(target, follow: true),
        ] {
            let result = perform(action, on: core)
            #expect(
                result.footer
                    == "No lineup for these screens has this Space"
            )
            // Read again, so the next press names one there is.
            #expect(result.reads == 1)
            for id in [window, other] {
                #expect(core.state.workspaces.space(of: id) == "1")
            }
            #expect(core.state.workspaces.activeSpace == "1")
        }
    }

    /// Out of the pocket it is a sticky window (#4233): it takes no
    /// named Space.
    @Test("a pocket window that is out")
    func pocketWindow() {
        let core = makeCore()
        let marked = core.state.markPocketWindow(window)
        #expect(marked)
        for action in [
            DesktopsAction.drop([window], target, follow: false),
            .drop([window], target, follow: true),
            .moveYours(target, follow: false),
            .moveYours(target, follow: true),
        ] {
            let result = perform(action, on: core)
            #expect(result.footer == "Sticky windows keep their Space")
            #expect(result.cues.isEmpty)
        }
    }

    @Test("a sticky window")
    func sticky() {
        let core = makeCore()
        var managed = core.state.windows[window]!
        managed.stickyScope = .global
        core.state.windows.upsert(managed)
        for follow in [false, true] {
            for action in [
                DesktopsAction.drop([window], target, follow: follow),
                .moveYours(target, follow: follow),
            ] {
                #expect(
                    perform(action, on: core).footer
                        == "Sticky windows keep their Space"
                )
            }
        }
    }

    /// Nothing on this side brings a window off its own Desktop
    /// (#4233): a drop leaves it, and neither pick runs.
    @Test("a window on another Desktop stays there")
    func otherDesktop() {
        let core = makeCore()
        core.state.awayWindows[away] = AwayWindow(
            id: away,
            pid: 900_402,
            appName: "Away",
            appBundleID: nil,
            nativeSpace: 2
        )
        core.state.rememberedSpaces[away] = .departed("9")
        for action in [
            DesktopsAction.drop([away], target, follow: false),
            .drop([away], target, follow: true),
            .swapWindowHere(away),
            .moveWindowHere(away),
        ] {
            let result = perform(action, on: core)
            #expect(
                result.footer
                    == "Windows on another Desktop can’t be moved here"
            )
            #expect(result.cues.isEmpty)
        }
        #expect(core.state.awayWindows[away] != nil)
        #expect(core.state.windows[away] == nil)
    }

    /// Tracked for a beat after a switch, or behind a full-screen
    /// app: no change to yours lifts its Desktop, so that is named
    /// first; full screen comes before it, as for a move.
    @Test("a swap names the Desktop before your window's state")
    func swapNamesTheDesktopFirst() {
        let core = makeCore()
        let other = WindowID(2)
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: other, pid: 900_401, appName: "Other")
            )
        )
        // Two Spaces: a sticky window trades within its own.
        core.state.workspaces.add(other, to: "9")
        core.state.apply(.windowFocused(window))
        var mine = core.state.windows[window]!
        mine.stickyScope = .global
        core.state.windows.upsert(mine)
        let swap = DesktopsAction.swapWindowHere(other)
        #expect(perform(swap, on: core).footer == "Yours is sticky")
        core.windowIsOnShownDesktop = { $0 != other }
        #expect(
            perform(swap, on: core).footer
                == "Windows on another Desktop can’t be moved here"
        )
        core.state.apply(.windowFullscreenChanged(window, isFullscreen: true))
        #expect(perform(swap, on: core).footer == "Yours is full screen")
    }

    @Test("both picks name its full screen before the Desktop")
    func picksNameFullScreenFirst() {
        let core = makeCore()
        let other = WindowID(2)
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: other, pid: 900_401, appName: "Other")
            )
        )
        core.state.apply(.windowFocused(window))
        core.windowIsOnShownDesktop = { $0 != other }
        let here = DesktopsAction.moveWindowHere(other)
        let swap = DesktopsAction.swapWindowHere(other)
        for pick in [here, swap] {
            #expect(
                perform(pick, on: core).footer
                    == "Windows on another Desktop can’t be moved here"
            )
        }
        core.state.apply(.windowFullscreenChanged(other, isFullscreen: true))
        #expect(
            perform(here, on: core).footer
                == JumpRowText.refusal(JumpMoveBlock.fullScreen)
        )
        #expect(
            perform(swap, on: core).footer
                == JumpRowText.refusal(JumpSwapBlock.fullScreen)
        )
    }

    @Test("a pocketed window")
    func pocketed() {
        let core = makeCore()
        let marked = core.state.markPocketWindow(window)
        #expect(marked)
        core.state.pocketWindow(window)
        let result = perform(.moveYours(target, follow: false), on: core)
        #expect(
            result.footer == "Pocketed windows can’t move into a Space"
        )
        #expect(result.cues.isEmpty)
    }

    @Test("a full-screen window of yours")
    func fullScreen() {
        let core = makeCore()
        core.state.apply(.windowFullscreenChanged(window, isFullscreen: true))
        let result = perform(.moveYours(target, follow: false), on: core)
        #expect(
            result.footer == "“App” is full screen and can't change Space"
        )
        #expect(result.cues.isEmpty)
    }

    @Test("your window's own Space")
    func alreadyThere() {
        let core = makeCore()
        core.state.workspaces.add(window, to: "9")
        core.state.workspaces.activate("9")
        let result = perform(
            .moveYours(target, follow: false),
            on: core
        )
        #expect(result.footer == "“App” is already in that Space")
        #expect(result.cues.isEmpty)
    }

    /// The sticky first window stays, and says why once; the others
    /// still go, as each is its own move.
    @Test("a follow whose window stays still moves the others")
    func followMovesTheRest() {
        let core = makeCore()
        let other = WindowID(2)
        let twin = WindowID(3)
        for id in [other, twin] {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(id: id, pid: 900_401, appName: "Other")
                )
            )
        }
        for id in [window, twin] {
            var managed = core.state.windows[id]!
            managed.stickyScope = .global
            core.state.windows.upsert(managed)
        }
        let result = perform(
            .drop([window, other, twin], target, follow: true),
            on: core
        )
        #expect(core.state.workspaces.space(of: other) == "9")
        #expect(core.state.workspaces.space(of: window) == "1")
        #expect(core.state.workspaces.activeSpace == "1")
        #expect(result.footer == "Sticky windows keep their Space")
    }
}
