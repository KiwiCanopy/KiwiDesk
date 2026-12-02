import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

private let bounds = CGRect(x: 0, y: 25, width: 1600, height: 1000)
private let space = SpaceID("1")
private let display = DisplayID(1)

/// A Scrolling Space of three titled windows on display 1, the
/// first focused, every bar Hidden live.
@MainActor
private func makeCore() -> KiwiCore {
    let core = makeTestCore()
    core.tiler.visibleBounds = { _ in bounds }
    for raw in 1...3 {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(UInt32(raw)),
                    pid: 900_041,
                    appName: "App \(raw)",
                    title: "Private \(raw).txt"
                )
            )
        )
    }
    core.execute("set_mode", args: [.string("1"), .string("scrolling")])
    core.state.workspaces.assign(space, to: display)
    core.state.workspaces.focus(WindowID(1), in: space)
    core.tiler.settings = core.tiler.settings.hidingEveryBar()
    return core
}

/// `settings` with Scrolling's App Bar at `visibility`.
private func showingAppBar(
    _ visibility: ShelfVisibility,
    over settings: TilingSettings
) -> TilingSettings {
    var out = settings
    out.scrolling.appBar.visibility = visibility
    return out
}

/// The card's desk wearing `look`.
@MainActor
private func desk(
    _ core: KiwiCore,
    _ look: TilingSettings
) throws -> LookCardDesk {
    try #require(core.lookCardDesk(wearing: look))
}

/// The card's shelf wearing `look`, over its own desk.
@MainActor
private func shelf(
    _ core: KiwiCore,
    _ look: TilingSettings
) throws -> LookCardShelfView? {
    core.lookCardShelf(on: try desk(core, look), wearing: look)
}

/// A look picker card draws the shelf the focused Space's area
/// would draw wearing that card's look, through the live bar views
/// (#3777): the card's look and not the live one, app names and
/// never window titles (#3719), Auto bars as if revealed (owner),
/// its strips outside the region the windows fill, and no panel.
/// Each case runs its control first.
@Suite("Look picker card shelf (#3777)", .serialized)
@MainActor
struct LookCardShelfTests {
    @Test("A card draws the bars its look shows, not the live ones")
    func wearsTheCardsLook() throws {
        let core = makeCore()
        // Control: the live look hides every bar, so its card has
        // no shelf.
        #expect(try shelf(core, core.tiler.settings) == nil)
        let look = showingAppBar(.always, over: core.tiler.settings)
        let view = try #require(try shelf(core, look))
        #expect(view.appBars.count == 1)
        #expect(view.shelves.count == 1)
    }

    @Test("A card's App Bar takes the look's own layout style")
    func threadsTheLayoutStyle() throws {
        let core = makeCore()
        core.tiler.settings.scrolling.appBar.titleCap = 7
        var look = showingAppBar(.always, over: core.tiler.settings)
        look.scrolling.appBar.titleCap = 31
        let view = try #require(try shelf(core, look))
        let bar = try #require(view.appBars.first)
        #expect(bar.drawnStyle?.resolvedTitleCap == 31)
    }

    @Test("Items name the app, never the window's title")
    func namesTheApp() throws {
        let core = makeCore()
        let look = showingAppBar(.always, over: core.tiler.settings)
        let view = try #require(try shelf(core, look))
        let items = try #require(view.appBars.first?.lastShown?.items)
        #expect(items.count == 3)
        for item in items {
            #expect(item.text == item.name)
            #expect(!item.text.contains("Private"))
        }
    }

    @Test("The Space Bar's front app names the app, never the window")
    func frontAppNamesTheApp() throws {
        let core = makeCore()
        var look = core.tiler.settings
        look.spaceBarStyle.visibility = .always
        look.spaceBarStyle.showFrontApp = true
        let view = try #require(try shelf(core, look))
        let front = try #require(
            view.spaceBars.first?.lastShown?.frontApp
        )
        // Control: the live segment names the window.
        #expect(
            core.frontApp(showing: space, style: look.spaceBarLook)?
                .app.title?.contains("Private") == true
        )
        #expect(front.title == nil)
    }

    @Test("An Auto bar draws as if revealed; a Hidden one draws none")
    func autoShowsRevealed() throws {
        let core = makeCore()
        let hidden = showingAppBar(.hidden, over: core.tiler.settings)
        #expect(try shelf(core, hidden) == nil)
        let auto = showingAppBar(.auto, over: core.tiler.settings)
        let view = try #require(try shelf(core, auto))
        #expect(view.appBars.count == 1)
    }

    @Test("The strips lie outside the region the windows fill")
    func stripsLeaveTheRegion() throws {
        let core = makeCore()
        var look = showingAppBar(.always, over: core.tiler.settings)
        look.spaceBarStyle.visibility = .always
        let desk = try #require(core.lookCardDesk(wearing: look))
        let view = try #require(try shelf(core, look))
        // Control: the reserving bars did shrink the region.
        #expect(desk.region.height < bounds.height)
        #expect(view.screen == desk.screen)
        #expect(!view.shelves.isEmpty)
        for shelf in view.shelves {
            let strip = try #require(shelf.drawn?.strip)
            #expect(!strip.intersects(desk.region))
        }
    }

    @Test("A card's shelf makes no panel and leaves the live one")
    func makesNoPanel() throws {
        let core = makeCore()
        let look = showingAppBar(.always, over: core.tiler.settings)
        let made = ShelfOverlay.panelsMade
        let view = try #require(try shelf(core, look))
        // A panel made and dropped still counts.
        #expect(ShelfOverlay.panelsMade == made)
        #expect(!view.shelves.isEmpty)
        for shelf in view.shelves {
            #expect(shelf.hosted)
            #expect(shelf.panel == nil)
            #expect(shelf.root.superview === view)
        }
        #expect(core.tiler.settings.scrolling.appBar.visibility == .hidden)
    }

    @Test("A hosted shelf mounts no pocket, whose piece makes a panel")
    func hostedMountsNoPocket() {
        let strip = CGRect(x: 0, y: 25, width: 1600, height: 30)
        let slot = CGRect(x: 1500, y: 25, width: 60, height: 30)
        let section = ShelfOverlay.Section(
            view: NSView(),
            slot: strip,
            plate: .zero,
            content: .zero
        )
        for hosted in [false, true] {
            let made = ShelfOverlay.panelsMade
            let overlay = ShelfOverlay()
            overlay.hosted = hosted
            #if DEBUG
                overlay.ordersPanel = false
            #endif
            overlay.show(
                strip: strip,
                edge: .top,
                shelf: KiwiShelf(),
                sheen: 0,
                sections: [section],
                pocket: .init(view: NSView(), slot: slot)
            )
            // Control: a live shelf takes the mount and a panel.
            #expect(overlay.pocket.isMounted == !hosted)
            #expect((ShelfOverlay.panelsMade > made) == !hosted)
            if hosted { #expect(overlay.pocket.panel == nil) }
        }
    }
}
