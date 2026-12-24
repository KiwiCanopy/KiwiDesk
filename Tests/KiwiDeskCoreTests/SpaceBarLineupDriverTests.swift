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

    /// Defines `name` as `space` on the area `on` lies in.
    private func define(
        _ name: String,
        _ space: String,
        on area: SpaceID,
        in core: KiwiCore
    ) throws {
        let slot = try #require(core.liveSlot(of: area))
        let reply = core.execute(
            "define_lineup",
            args: [
                .string(name),
                .object([slot.description: .string(space)]),
            ]
        )
        #expect(reply.isSuccess)
    }

    /// Its Space is not shown, so the current lineup stays none and
    /// no settle has anything to report.
    @Test(
        "defining a lineup draws the cell, deleting it takes it away",
        .enabled(if: NSScreen.main != nil)
    )
    func repaints() throws {
        let (core, display) = try makeCore()
        let overlay = try #require(core.spaceBars.overlayForTesting(display))
        #expect(overlay.lineupView.isHidden)
        let shown = try #require(
            core.state.workspaces.currentSpace(on: display)
        )
        try define("Mail", "elsewhere", on: shown, in: core)
        #expect(!overlay.lineupView.isHidden)
        #expect(overlay.lineupView.lineup.name == nil)
        core.execute("delete_lineup", args: [.string("Mail")])
        #expect(overlay.lineupView.isHidden)
    }

    /// Both show the one Space on screen, so nothing moves but the
    /// name.
    @Test(
        "showing a lineup like the current one renames the cell",
        .enabled(if: NSScreen.main != nil)
    )
    func alikeLineups() throws {
        let (core, display) = try makeCore()
        let overlay = try #require(core.spaceBars.overlayForTesting(display))
        let shown = try #require(
            core.state.workspaces.currentSpace(on: display)
        )
        for name in ["Mail", "Work"] {
            try define(name, shown.raw, on: shown, in: core)
        }
        #expect(overlay.lineupView.lineup.name == "Mail")
        core.execute("focus_lineup", args: [.string("Work")])
        #expect(overlay.lineupView.lineup.name == "Work")
    }

    /// Read where the lineup keeps its room, before anything draws.
    @Test(
        "the shelf keeps room for the cell",
        .enabled(if: NSScreen.main != nil)
    )
    func planKeepsRoom() throws {
        let (core, _) = try makeCore()
        let settings = core.tiler.settings
        let items = (1...3).map {
            SpaceBarOverlay.Item(
                space: SpaceID($0),
                spaceGlyph: .text("\($0)", tinted: true),
                apps: [],
                active: $0 == 1,
                after: .none
            )
        }
        let need = { (lineup: SpaceBarLineup?) in
            core.shelfPlans(
                visible: CGRect(x: 0, y: 0, width: 1200, height: 800),
                settings: settings,
                mode: .bsp,
                spaceItems: items,
                lineup: lineup,
                app: nil,
                pocket: false,
                hover: [],
                drawn: { $0.drawnAtRest }
            ).first?.needs[.space]
        }
        let bare = try #require(need(nil))
        let kept = try #require(need(SpaceBarLineup.none))
        let extent = SpaceBarLineup.extent(
            SpaceBarLineup.none,
            depth: 40,
            gap: settings.spaceBarLook.itemGap
        )
        #expect(abs(kept - bare - extent) < 0.01)
    }

    /// The cell's own button speaks its name (#2941).
    @Test(
        "the hover's name stays hidden from VoiceOver",
        .enabled(if: NSScreen.main != nil)
    )
    func hoverIsUnspoken() throws {
        let (core, _) = try makeCore()
        let peek = core.shelves.peek
        defer { peek.panel.panel?.orderOut(nil) }
        let content = try #require(
            core.barPeekContent(.lineup("Mail"), on: nil)
        )
        peek.panel.show(
            content,
            shelf: KiwiShelf(),
            edge: .bottom,
            anchor: CGRect(x: 100, y: 0, width: 20, height: 20),
            strip: CGRect(x: 0, y: 0, width: 1440, height: 30),
            visible: CGRect(x: 0, y: 0, width: 1440, height: 900),
            fades: false
        )
        let panel = try #require(peek.panel.panel)
        #expect(!panel.isAccessibilityElement())
    }

    @Test(
        "the open list holds a bar that hides",
        .enabled(if: NSScreen.main != nil)
    )
    func listHoldsTheBar() throws {
        let (core, display) = try makeCore()
        let overlay = try #require(core.spaceBars.overlayForTesting(display))
        let shown = try #require(
            core.state.workspaces.currentSpace(on: display)
        )
        try define("Mail", shown.raw, on: shown, in: core)
        let panel = try #require(overlay.lineupView.window)
        let peek = core.shelves.peek
        peek.menuTrackingOverride = true
        #expect(!peek.menuTracks(on: panel))
        #expect(overlay.lineupView.accessibilityPerformPress())
        #expect(peek.menuTracks(on: panel))
    }
}
