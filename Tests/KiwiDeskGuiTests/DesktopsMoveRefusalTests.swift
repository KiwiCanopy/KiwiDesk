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
    private let hidden = DesktopsStateTests.desktop(
        2,
        shown: false,
        [DesktopsStateTests.line("9", [])]
    )
    private let shown = DesktopsStateTests.desktop(
        1,
        shown: true,
        [DesktopsStateTests.line("9", [])]
    )

    /// Desktops 1 and 2 on one screen, 1 shown.
    private func makeCore() -> KiwiCore {
        LocalizationManager.shared.select("en")
        // The host may have the bridge, which would move its windows.
        WMBridge.classResolverOverride = { _ in nil }
        let core = makeTestCore()
        core.desktopMemory.appMove.isAvailable = { true }
        core.desktopMemory.appMove.listed = { _ in [] }
        core.desktopMemory.appMove.assign = { _, _ in false }
        core.desktopMemory.readDesktops = {
            DesktopSnapshot(
                authority: 1,
                mainUUID: "A",
                mainCurrentSpace: 1,
                currentSpaces: ["A": 1],
                spaces: [1, 2].map {
                    NativeSpace(
                        id: $0,
                        displayUUID: "A",
                        isCurrent: $0 == 1,
                        isUser: true
                    )
                }
            )
        }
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

    private func target(_ desktop: DesktopOverview.Desktop) -> DesktopsTarget {
        DesktopsTarget(
            space: "9",
            desktop: desktop,
            display: DisplayID(1),
            lastFocused: nil
        )
    }

    /// The footer's words after `action`, and what was cued.
    private func perform(
        _ action: DesktopsAction,
        on core: KiwiCore
    ) -> (footer: String?, cues: [String]) {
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
        JumpPanelController(core: core).perform(
            action,
            in: DesktopOverview(screens: [], yours: window),
            model: model
        )
        return (model.desktops?.refusal, cues)
    }

    /// Out of the pocket it is a sticky window (#4233): it takes no
    /// named Space.
    @Test("a pocket window that is out, on a Space of another Desktop")
    func pocketWindow() {
        let core = makeCore()
        defer { WMBridge.classResolverOverride = nil }
        let marked = core.state.markPocketWindow(window)
        #expect(marked)
        for action in [
            DesktopsAction.drop([window], target(hidden), follow: false),
            .drop([window], target(hidden), follow: true),
            .moveYours(target(hidden), follow: false),
            .moveYours(target(hidden), follow: true),
        ] {
            let result = perform(action, on: core)
            #expect(result.footer == "Sticky windows keep their Space")
            #expect(result.cues.isEmpty)
        }
    }

    @Test("a sticky window, on a Space of the shown Desktop too")
    func sticky() {
        let core = makeCore()
        defer { WMBridge.classResolverOverride = nil }
        var managed = core.state.windows[window]!
        managed.stickyScope = .global
        core.state.windows.upsert(managed)
        for desktop in [hidden, shown] {
            for follow in [false, true] {
                for action in [
                    DesktopsAction.drop(
                        [window],
                        target(desktop),
                        follow: follow
                    ),
                    .moveYours(target(desktop), follow: follow),
                ] {
                    #expect(
                        perform(action, on: core).footer
                            == "Sticky windows keep their Space"
                    )
                }
            }
        }
    }

    @Test("a full-screen window of yours, by where it was sent")
    func fullScreen() {
        let core = makeCore()
        defer { WMBridge.classResolverOverride = nil }
        core.state.apply(.windowFullscreenChanged(window, isFullscreen: true))
        let away = perform(
            .moveYours(target(hidden), follow: false),
            on: core
        )
        #expect(away.footer == "Full-screen windows can’t change Desktop")
        let here = perform(.moveYours(target(shown), follow: false), on: core)
        #expect(
            here.footer == "“App” is full screen and can't change Space"
        )
        #expect(away.cues.isEmpty && here.cues.isEmpty)
    }

    @Test("your window's own Space")
    func alreadyThere() {
        let core = makeCore()
        defer { WMBridge.classResolverOverride = nil }
        core.state.workspaces.add(window, to: "9")
        core.state.workspaces.activate("9")
        let result = perform(
            .moveYours(target(shown), follow: false),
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
        defer { WMBridge.classResolverOverride = nil }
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
            .drop([window, other, twin], target(shown), follow: true),
            on: core
        )
        #expect(core.state.workspaces.space(of: other) == "9")
        #expect(core.state.workspaces.space(of: window) == "1")
        #expect(core.state.workspaces.activeSpace == "1")
        #expect(result.footer == "Sticky windows keep their Space")
    }
}
