import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The lineup cell through the real bar driver (#4230): the plan
/// keeps its room, the bar draws it, and defining or deleting a
/// lineup repaints at once.
@Suite("Space Bar lineup cell driver (#4230)", .serialized)
@MainActor
struct SpaceBarLineupDriverTests {
    private func makeCore() throws -> (core: KiwiCore, display: DisplayID) {
        let screen = try #require(NSScreen.screens.first)
        let display = try #require(screen.kiwiDisplay)
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in screen.frame }
        core.state.apply(.displaysChanged([display]))
        core.resolveSpaceDisplays(mainID: display.id)
        var settings = core.tiler.settings
        settings.spaceBarStyle.visibility = .always
        settings.kiwishelf.thickness = 40
        core.tiler.settings = settings
        core.desktopMemory.userSpaceVerdict = { _ in true }
        core.updateBars()
        return (core, display.id)
    }

    @Test(
        "defining a lineup draws the cell, deleting it takes it away",
        .enabled(if: NSScreen.main != nil)
    )
    func repaints() throws {
        let (core, display) = try makeCore()
        let overlay = try #require(core.spaceBars.overlayForTesting(display))
        #expect(overlay.lineupView.isHidden)
        let space = try #require(
            core.state.workspaces.currentSpace(on: display)
        )
        let slot = try #require(core.liveSlot(of: space))
        let defined = core.execute(
            "define_lineup",
            args: [
                .string("Mail"),
                .object([slot.description: .string(space.raw)]),
            ]
        )
        #expect(defined.isSuccess)
        #expect(!overlay.lineupView.isHidden)
        #expect(overlay.lineupView.lineup.name == "Mail")
        core.execute("delete_lineup", args: [.string("Mail")])
        #expect(overlay.lineupView.isHidden)
    }
}
