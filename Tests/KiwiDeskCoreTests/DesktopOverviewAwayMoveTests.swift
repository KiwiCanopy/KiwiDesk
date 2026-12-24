import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The Desktops side moves no window whose Desktop no screen shows
/// (#4233), while `move_to_desktop` still does, answering in its one
/// verdict's words (#3171). Over the #888 fixture (Desktops 1–2 on
/// `UUID-A`, ids 10/11; 3–4 on `UUID-B`, ids 20/21), Desktops 1 and
/// 3 shown; the window sits on Desktop 2.
/// `WMBridge.classResolverOverride` is process-global, so serialized.
@Suite("Desktop overview: away moves (#3171)", .serialized)
@MainActor
struct DesktopOverviewAwayMoveTests {
    private let tracked = WindowID(7)
    private let away = WindowID(9)
    private let mail = SpaceID("mail")

    private func makeCore() -> KiwiCore {
        DesktopVerbBridge.reset()
        WMBridge.classResolverOverride = { desktopVerbBridgeClasses[$0] }
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: tracked, pid: 900_002, appName: "Here")
            )
        )
        var entry = AwayWindow(
            id: away,
            pid: 900_001,
            appName: "Away",
            appBundleID: "com.example.away",
            title: "Elsewhere",
            nativeSpace: 11
        )
        entry.isUp = true
        core.state.awayWindows[away] = entry
        return core
    }

    private func teardown() {
        WMBridge.classResolverOverride = nil
    }

    @Test("an away window is refused, and the door moves nothing")
    func awayIsRefused() {
        let core = makeCore()
        defer { teardown() }
        core.state.workspaces.ensureSpace(mail)
        core.state.rememberedSpaces[away] = .departed("old")
        for follow in [false, true] {
            #expect(
                core.overviewMoveRefusal(away, into: mail, follow: follow)
                    == .onAnotherDesktop
            )
            #expect(!core.overviewMove(away, into: mail, follow: follow))
        }
        #expect(DesktopVerbBridge.moves.isEmpty)
        #expect(core.state.rememberedSpace(of: away) == "old")
        #expect(core.isOnAnotherDesktop(away))
        #expect(!core.isOnAnotherDesktop(tracked))
        #expect(!core.isOnAnotherDesktop(WindowID(99)))
    }

    /// A slow app's window stays tracked for a beat after the switch
    /// away, so the compositor decides.
    @Test("a tracked window the compositor puts elsewhere is refused")
    func trackedElsewhereIsRefused() {
        let core = makeCore()
        defer { teardown() }
        core.state.workspaces.ensureSpace(mail)
        #expect(
            core.overviewMoveRefusal(tracked, into: mail, follow: false) == nil
        )
        core.windowIsOnShownDesktop = { [tracked] in $0 != tracked }
        #expect(core.isOnAnotherDesktop(tracked))
        #expect(
            core.overviewMoveRefusal(tracked, into: mail, follow: false)
                == .onAnotherDesktop
        )
        // A hidden app's window is on no shown Desktop, and reads here.
        core.windowIsOnShownDesktop = { _ in false }
        #expect(!core.windowIsAway(WindowID(99)))
        // Filed and not tracked again yet: nothing to move.
        core.windowIsOnShownDesktop = { _ in true }
        #expect(core.isOnAnotherDesktop(away))
    }

    @Test("full screen is named ahead of the Desktop")
    func fullScreenIsNamedFirst() {
        let core = makeCore()
        defer { teardown() }
        core.state.workspaces.ensureSpace(mail)
        core.desktopMemory.topology.pinnedSpaces?.append(
            authoritySpace(98, display: "UUID-A", isUser: false)
        )
        core.state.awayWindows[away]?.nativeSpace = 98
        core.state.apply(.windowFullscreenChanged(tracked, isFullscreen: true))
        core.windowIsOnShownDesktop = { _ in false }
        #expect(
            core.overviewMoveRefusal(away, into: mail, follow: false)
                == .fullScreenKeepsSpace(window: "Elsewhere")
        )
        #expect(
            core.overviewMoveRefusal(tracked, into: mail, follow: false)
                == .fullScreenKeepsSpace(window: "Here")
        )
    }

    @Test("the verb answers with the verdict's words")
    func verbSpeaksTheVerdict() {
        let core = makeCore()
        defer { teardown() }
        core.state.awayWindows[away]?.isUp = false
        let response = core.execute(
            "move_to_desktop_and_follow",
            args: [.number(2), .null, .number(Double(away.raw))]
        )
        #expect(response.error == DesktopMoveRefusal.followHidden.message)
    }

    @Test("a sticky away window refuses a named Space")
    func stickyAgrees() {
        let core = makeCore()
        defer { teardown() }
        core.state.keptIntents[away] = .init(
            pid: 900_001,
            parked: .init(sticky: .global)
        )
        let response = core.execute(
            "move_to_desktop",
            args: [.number(1), .string("mail"), .number(Double(away.raw))]
        )
        #expect(response.error == DesktopMoveRefusal.sticky.message)
        #expect(DesktopVerbBridge.moves.isEmpty)
    }
}
