import AppKit
import Testing

@testable import KiwiDeskCore

/// The bars the Space overview draws in each Space (#4528): what that
/// Space would show if it were in use, always visible bars only, with
/// the live desk left as it is.
@Suite(
    "A Space's own bars in the overview (#4528)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct SpaceShelfTests {
    static let bounds = CGRect(x: 0, y: 25, width: 1600, height: 1000)
    private static let display = DisplayID(1)

    /// Space 1 in use with windows 1 and 2, Space 2 with 3 and 4, both
    /// Scrolling, both bars always visible on two edges.
    func makeCore() -> KiwiCore {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in Self.bounds }
        for raw in 1...4 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(raw)),
                        pid: 900_041,
                        appName: "App \(raw)",
                        title: "Title \(raw)"
                    )
                )
            )
        }
        for name in ["1", "2"] {
            let space = SpaceID(name)
            core.execute(
                "set_mode",
                args: [.string(name), .string("scrolling")]
            )
            core.state.workspaces.assign(space, to: Self.display)
        }
        for raw: UInt32 in [3, 4] {
            core.state.workspaces.add(WindowID(raw), to: "2")
        }
        core.state.workspaces.stampFocus(WindowID(4), in: "2")
        core.state.workspaces.activate("1")
        core.state.workspaces.focus(WindowID(1), in: "1")
        var settings = core.tiler.settings
        settings.spaceBarStyle.visibility = .always
        settings.spaceBarStyle.edge = .top
        settings.scrolling.appBar.visibility = .always
        settings.appBarStyle.edge = .bottom
        core.tiler.settings = settings
        return core
    }

    private func spaceBar(
        _ shelf: SpaceShelf
    ) throws -> SpaceBarManager.Bar {
        try #require(shelf.shelves.compactMap(\.space).first)
    }

    private func appBar(_ shelf: SpaceShelf) throws -> AppBarManager.Bar {
        try #require(shelf.shelves.compactMap(\.app).first)
    }

    private func lit(_ bar: SpaceBarManager.Bar) -> [String] {
        bar.items.filter(\.active).compactMap(\.space?.raw)
    }

    @Test("its own chip is lit and its own windows are listed")
    func ownContent() throws {
        let core = makeCore()
        let shown = try #require(core.spaceShelf(of: "1"))
        let other = try #require(core.spaceShelf(of: "2"))
        #expect(try lit(spaceBar(shown)) == ["1"])
        #expect(try lit(spaceBar(other)) == ["2"])
        // The glyph that would hold the focus is marked, as on the desk.
        for (shelf, focus) in [(shown, WindowID(1)), (other, WindowID(4))] {
            let marked = try spaceBar(shelf).items.flatMap(\.apps)
                .filter(\.focused).map(\.windows)
            #expect(marked == [[focus]])
        }
        #expect(
            try appBar(shown).items.map(\.id) == [WindowID(1), WindowID(2)]
        )
        let bar = try appBar(other)
        #expect(bar.items.map(\.id) == [WindowID(3), WindowID(4)])
        #expect(bar.activeIndex == 1)
        #expect(bar.items.map(\.text).contains("Title 4"))
        #expect(other.namesWindow)
    }

    /// The picture draws such a Space unfilled, its bars showing.
    @Test("KiwiVision's fill of the Space in use hides no other's bars")
    func visionFill() {
        let core = makeCore()
        for name in ["1", "2"] {
            core.execute("set_mode", args: [.string(name), .string("bsp")])
        }
        _ = core.state.setVisionFill(
            VisionFill(shape: MaximizeShape(axis: nil))
        )
        #expect(core.spaceShelf(of: "1") == nil)
        #expect(core.spaceShelf(of: "2") != nil)
    }

    @Test("the strip a pointer holds on the live bar stays there")
    func heldStrip() throws {
        let core = makeCore()
        for raw: UInt32 in 10..<30 {
            core.state.windows.upsert(
                ManagedWindow(
                    id: WindowID(raw),
                    pid: 900_041,
                    appName: "App \(raw)"
                )
            )
            core.state.workspaces.add(WindowID(raw), to: "2")
        }
        let free = try #require(core.spaceShelf(of: "2"))
        let style = core.tiler.settings.spaceBarLook
        let held = SpaceBarStrip.Drawn(
            window: SpaceBarStrip.window(
                count: 22,
                span: style.resolvedGlyphSpan,
                anchor: 21
            ),
            count: 22
        )
        core.spaceBars.stripHover("2", held, inside: true)
        let live = core.spaceBarItems(
            placement: PlacementID(display: Self.display, area: 0),
            style: style
        )
        #expect(live.first { $0.space == "2" }?.drawn == held)
        #expect(try #require(core.spaceShelf(of: "2")) == free)
    }

    @Test("the live desk stays as it was")
    func leavesTheDesk() throws {
        let core = makeCore()
        let before = core.state.workspaces
        _ = try #require(core.spaceShelf(of: "2"))
        #expect(core.state.workspaces.activeSpace == before.activeSpace)
        #expect(core.state.workspaces.lastFocused == before.lastFocused)
        #expect(
            core.state.workspaces["2"]?.focused == before["2"]?.focused
        )
        let live = core.appBarContent(
            on: Self.display,
            settings: core.tiler.settings
        )
        #expect(live?.space.id == "1")
    }

    @Test("only a bar that is always visible is drawn")
    func alwaysOnly() throws {
        for other in [ShelfVisibility.auto, .hidden] {
            let core = makeCore()
            core.tiler.settings.scrolling.appBar.visibility = other
            let shelf = try #require(core.spaceShelf(of: "2"))
            #expect(shelf.shelves.compactMap(\.app).isEmpty, "\(other)")
            core.tiler.settings.spaceBarStyle.visibility = other
            #expect(core.spaceShelf(of: "2") == nil, "\(other)")
        }
    }

    @Test("one that hides by itself stays beside an always visible one")
    func sharedEdge() throws {
        let core = makeCore()
        core.tiler.settings.scrolling.appBar.visibility = .auto
        core.tiler.settings.appBarStyle.edge = .top
        let shelf = try #require(core.spaceShelf(of: "2"))
        #expect(shelf.shelves.count == 1)
        #expect(shelf.shelves.first?.app != nil)
    }

    @Test("a layout without an App Bar shows none")
    func perLayout() throws {
        let core = makeCore()
        core.execute("set_mode", args: [.string("2"), .string("bsp")])
        let shelf = try #require(core.spaceShelf(of: "2"))
        #expect(shelf.shelves.compactMap(\.app).isEmpty)
        #expect(
            try #require(core.spaceShelf(of: "1")).shelves
                .compactMap(\.app).count == 1
        )
    }

    @Test(
        "the region is what the strips leave",
        arguments: AppBarEdge.allCases
    )
    func region(edge: AppBarEdge) throws {
        let core = makeCore()
        core.tiler.settings.scrolling.appBar.visibility = .hidden
        core.tiler.settings.spaceBarStyle.edge = edge
        let shelf = try #require(core.spaceShelf(of: "2"))
        let strip = try #require(shelf.shelves.first?.strip)
        let region = shelf.region
        #expect(shelf.bounds == Self.bounds)
        #expect(!region.isEmpty)
        #expect(!region.intersects(strip))
        #expect(Self.bounds.contains(region))
        // Nothing but the bar's own side is given up.
        #expect(
            edge.isHorizontal
                ? region.width == Self.bounds.width
                : region.height == Self.bounds.height
        )
    }

    /// A Space not in use parks its floats at the screen's corner,
    /// where each would read hidden.
    @Test(
        "a parked float is judged where it will stand",
        arguments: [("2", 3), ("1", 1)] as [(SpaceID, UInt32)]
    )
    func parkedFloat(_ float: (space: SpaceID, window: UInt32)) throws {
        let core = makeCore()
        let id = WindowID(float.window)
        core.state.setFloating(id, true)
        let home = CGRect(x: 300, y: 300, width: 200, height: 200)
        core.tiler.seedStash(id, frame: home)
        let space = try #require(core.state.workspaces[float.space])
        let placed = core.windowPlacements(of: space, floats: [id])
        #expect(placed[id]?.frame == home)
        #expect(placed[id]?.visibility == .visible)
    }
}
