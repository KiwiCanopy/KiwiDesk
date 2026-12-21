import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

// The #670 stand-down as the two bar-title paths see it. Split
// from `FullscreenStandDownTests.swift` at the §2.1 hard ceiling.

private let barWindow = WindowID(1)

private func barTitleWindow() -> ManagedWindow {
    ManagedWindow(
        id: barWindow,
        pid: pid_t(barWindow.raw),
        appName: "App\(barWindow.raw)"
    )
}

@MainActor
extension FullscreenStandDownTests {
    /// The title-refresh gate stands down with the bars — and
    /// does so BECAUSE they did, not by re-deciding it.
    ///
    /// This is where the gate and the drivers meet: `updateBars`
    /// runs for real under each verdict, and the gate is then
    /// asked what the painted record says
    /// (`AppBarManager.showsTitle(of:)`). The predecessor asked
    /// the gate alone, against its own copy of the rule — which
    /// is how a three-rule copy of a five-gate policy passed here
    /// while disagreeing with the Space Bar driver (review
    /// 2026-08-20). A copy that cannot exist cannot drift.
    @Test(
        "A fullscreen space schedules no title refresh",
        .enabled(if: NSScreen.main != nil)
    )
    func titleRefreshStandsDown() throws {
        let core = makeCore()
        let screen = try #require(NSScreen.screens.first)
        let display = try #require(screen.kiwiDisplay)
        core.state.apply(.displaysChanged([display]))
        core.state.apply(.windowCreated(barTitleWindow()))
        core.resolveSpaceDisplays(mainID: display.id)
        let spaceID = core.state.workspaces.space(of: barWindow)!
        _ = core.execute(
            "set_mode",
            args: [.string(spaceID.raw), .string("monocle")]
        )
        core.tiler.settings.barEdge = .top
        core.tiler.settings.spaceBarStyle.showFrontApp = false

        // A user desktop schedules, so the negative below cannot
        // pass by the fixture simply never qualifying.
        core.desktopMemory.userSpaceVerdict = { _ in true }
        core.updateBars()
        core.deferred.cancel(.barTitleRefresh)
        core.handleTitleChangedForBars(barWindow)
        #expect(core.deferred.task(for: .barTitleRefresh) != nil)

        core.desktopMemory.userSpaceVerdict = { _ in false }
        core.updateBars()
        core.deferred.cancel(.barTitleRefresh)
        core.handleTitleChangedForBars(barWindow)
        #expect(core.deferred.task(for: .barTitleRefresh) == nil)
    }

    /// The Space Bar driver's half of the same seam — and the
    /// only place the `frontWindow` hop is observed at all.
    ///
    /// `SpaceBarDriverTests` asserts what `frontApp` RETURNS and
    /// the gate's own suite paints its bar by hand, so dropping
    /// `frontWindow` on the way into `SpaceBarManager.Bar` left
    /// both green while the Space Bar half of the refresh died
    /// (mutation, 2026-08-20).
    /// Driving the real `updateBars` reaches the user-Desktop
    /// verdict, so the test pins it on its core: unpinned, it reds
    /// on a dev machine whenever a fullscreen window is front.
    @Test(
        "The Space Bar driver arms the gate through its bar",
        .enabled(if: NSScreen.main != nil)
    )
    func spaceBarTitleRefreshStandsDown() throws {
        let core = makeCore()
        let screen = try #require(NSScreen.screens.first)
        let display = try #require(screen.kiwiDisplay)
        core.state.apply(.displaysChanged([display]))
        core.state.apply(.windowCreated(barTitleWindow()))
        core.resolveSpaceDisplays(mainID: display.id)
        core.state.apply(.windowFocused(barWindow))
        core.tiler.settings.spaceBarStyle.visibility = .always
        core.tiler.settings.spaceBarStyle.showFrontApp = true
        // Since #937 an icon-only App Bar no longer stands down;
        // it stays silent here only because no App Bar is ever
        // painted in this fixture, so the arm below is the
        // Space Bar's.

        core.desktopMemory.userSpaceVerdict = { _ in true }
        core.updateBars()
        core.deferred.cancel(.barTitleRefresh)
        core.handleTitleChangedForBars(barWindow)
        #expect(core.deferred.task(for: .barTitleRefresh) != nil)

        // ...about THAT window, not any window.
        core.deferred.cancel(.barTitleRefresh)
        core.handleTitleChangedForBars(WindowID(999))
        #expect(core.deferred.task(for: .barTitleRefresh) == nil)

        core.desktopMemory.userSpaceVerdict = { _ in false }
        core.updateBars()
        core.deferred.cancel(.barTitleRefresh)
        core.handleTitleChangedForBars(barWindow)
        #expect(core.deferred.task(for: .barTitleRefresh) == nil)
    }
}
