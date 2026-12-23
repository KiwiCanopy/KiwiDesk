import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Where the lineup cell stands and the room it keeps (#4230): fixed
/// at the run's outer end, outside the scrolling Spaces, its length
/// a matter of the bar's thickness alone.
@Suite("Space Bar lineup cell layout (#4230)", .serialized)
@MainActor
struct SpaceBarLineupCellTests {
    private static let depth: CGFloat = 40
    private static let display = DisplayID(1)

    private static func lineup(
        _ name: String = "1",
        atEnd: Bool = false
    ) -> SpaceBarLineup {
        var shelf = KiwiShelf()
        shelf.order = .appsFirst
        return SpaceBarLineup(name: name, glyph: .text(name, tinted: true))
            .placed(besideAppBar: atEnd, shelf: shelf)
    }

    private static func items(_ count: Int) -> [SpaceBarOverlay.Item] {
        (1...count).map {
            SpaceBarOverlay.Item(
                space: SpaceID($0),
                spaceGlyph: .text("\($0)", tinted: true),
                apps: [],
                active: $0 == 1,
                after: .none
            )
        }
    }

    private static func look(
        _ alignment: KiwiShelf.Alignment = .center,
        edge: AppBarEdge = .top
    ) -> SpaceBarLook {
        var look = SpaceBarLook()
        look.alignment = alignment
        look.edge = edge
        look.liquidGlass = false
        return look
    }

    private static func shown(
        _ lineup: SpaceBarLineup?,
        count: Int = 3,
        axis: CGFloat = 1000,
        look: SpaceBarLook = look(),
        front: Bool = false
    ) throws -> SpaceBarOverlay {
        LiquidGlassGate.override = { false }
        let manager = SpaceBarManager()
        let horizontal = look.edge.isHorizontal
        manager.sync([
            SpaceBarManager.Bar(
                placement: PlacementID(display: display, area: 0),
                items: items(count),
                lineup: lineup,
                frontApp: front
                    ? .init(
                        name: "App",
                        icon: nil,
                        glyph: nil,
                        focused: true,
                        count: 1
                    ) : nil,
                strip: CGRect(
                    x: 0,
                    y: 0,
                    width: horizontal ? axis : depth,
                    height: horizontal ? depth : axis
                ),
                style: look,
                stateMarkColors: StateMarkColors(
                    sticky: "#ffffff",
                    floating: "#ffffff",
                    pocket: "#ffffff"
                )
            )
        ])
        return try #require(manager.overlayForTesting(display))
    }

    /// The drawn items' span along the axis, in the root.
    private static func run(
        _ overlay: SpaceBarOverlay,
        horizontal: Bool = true
    ) -> ClosedRange<CGFloat> {
        let frames = overlay.itemViews.map {
            overlay.root.convert($0.bounds, from: $0)
        }
        let all = frames.dropFirst().reduce(frames[0]) { $0.union($1) }
        return horizontal ? all.minX...all.maxX : all.minY...all.maxY
    }

    @Test("44 pt at a 40 pt bar, 58 with the rule and its gaps")
    func length() {
        #expect(SpaceBarLineup.cellLength(depth: 40) == 44)
        #expect(
            SpaceBarLineup.extent(Self.lineup(), depth: 40, gap: 6) == 58
        )
        #expect(SpaceBarLineup.extent(nil, depth: 40, gap: 6) == 0)
    }

    @Test("the cell leads the run and the pair is centred together")
    func leadsCentred() throws {
        let overlay = try Self.shown(Self.lineup())
        let cell = overlay.lineupView.frame
        let run = Self.run(overlay)
        let gap = Self.look().itemGap
        #expect(!overlay.lineupView.isHidden)
        #expect(cell.width == 44 && cell.height == 40)
        #expect(
            abs(run.lowerBound - cell.maxX - 2 * gap - 2) < 0.01
        )
        #expect(abs(cell.minX - (1000 - run.upperBound)) < 0.01)
        let rule = overlay.lineupDivider.frame
        #expect(rule.minX >= cell.maxX && rule.maxX <= run.lowerBound)
        #expect(overlay.plateFrame.minX <= cell.minX)
        #expect(overlay.plateFrame.maxX >= run.upperBound)
    }

    @Test("beside a leading App Bar it closes the run")
    func closesTheRun() throws {
        let overlay = try Self.shown(
            Self.lineup(atEnd: true),
            look: Self.look(.start)
        )
        let run = Self.run(overlay)
        let cell = overlay.lineupView.frame
        #expect(run.lowerBound == SpaceBarItemView.pad)
        #expect(cell.minX > run.upperBound)
        #expect(overlay.lineupDivider.frame.minX > run.upperBound)
        #expect(overlay.lineupDivider.frame.maxX < cell.minX)
        #expect(overlay.plateFrame.maxX >= cell.maxX)
    }

    @Test("only an App Bar that comes first moves it to the end")
    func placement() {
        var shelf = KiwiShelf()
        shelf.order = .spacesFirst
        let cell = Self.lineup()
        #expect(!cell.placed(besideAppBar: true, shelf: shelf).atEnd)
        shelf.order = .appsFirst
        #expect(cell.placed(besideAppBar: true, shelf: shelf).atEnd)
        #expect(!cell.placed(besideAppBar: false, shelf: shelf).atEnd)
    }

    @Test("a vertical bar keeps the length and turns nothing")
    func vertical() throws {
        let overlay = try Self.shown(
            Self.lineup(),
            look: Self.look(edge: .left)
        )
        let cell = overlay.lineupView.frame
        #expect(cell.width == 40 && cell.height == 44)
        #expect(cell.maxY < Self.run(overlay, horizontal: false).lowerBound)
    }

    @Test("the name never moves anything")
    func constantLength() throws {
        let short = try Self.shown(Self.lineup("1"))
        let long = try Self.shown(Self.lineup("WWWWWW"))
        let none = try Self.shown(SpaceBarLineup.none)
        #expect(short.lineupView.frame == long.lineupView.frame)
        #expect(short.lineupView.frame == none.lineupView.frame)
        #expect(Self.run(short) == Self.run(long))
    }

    @Test("a full bar scrolls the Spaces and never the cell")
    func overflow() throws {
        let overlay = try Self.shown(Self.lineup(), count: 20, axis: 400)
        let cell = overlay.lineupView.frame
        #expect(overlay.itemContainer.frame.minX >= cell.maxX)
        #expect(overlay.itemContainer.frame.maxX <= 400)
        #expect(overlay.moveRun(to: 80, animated: false))
        #expect(overlay.lineupView.frame == cell)
        // Its Spaces are drop targets past the cell alone, and the
        // autoscroll's end starts past it too.
        #expect(overlay.hitFrames.allSatisfy { $0.frame.minX >= cell.maxX })
        let geom = try #require(overlay.scrollGeom)
        #expect(geom.leadingAxis >= cell.maxX)
        let hit = { (x: CGFloat) in
            SpaceBarOverlay.fadeHit(
                at: CGPoint(x: x, y: 20),
                strip: geom.strip,
                fades: geom.fades,
                leadingAxis: geom.leadingAxis,
                trailingAxis: geom.trailingAxis,
                horizontal: true
            )
        }
        #expect(hit(cell.midX) == nil)
        #expect(hit(geom.leadingAxis + 1) == .back)
    }

    @Test("a pinned front app keeps its place past the cell")
    func pinnedFront() throws {
        let overlay = try Self.shown(
            Self.lineup(),
            count: 20,
            axis: 600,
            front: true
        )
        let placed = try #require(overlay.frontPlacement)
        #expect(placed.pinnedBound == 600)
        #expect(placed.after > overlay.itemContainer.frame.maxX)
        let cell = overlay.lineupView.frame
        #expect(cell.minX >= 0)
        #expect(cell.maxX <= overlay.itemContainer.frame.minX)
    }

    @Test(
        "the length the shelf plans is the one the bar draws",
        arguments: [false, true]
    )
    func needMatchesTheDraw(atEnd: Bool) throws {
        let lineup = Self.lineup(atEnd: atEnd)
        let look = Self.look(atEnd ? .start : .end)
        let need = SpaceBarOverlay.naturalLength(
            items: Self.items(3),
            lineup: lineup,
            depth: Self.depth,
            look: look
        )
        let bare = SpaceBarOverlay.activeExtent(
            items: Self.items(3),
            depth: Self.depth,
            look: look
        )
        let floor = SpaceBarOverlay.activeExtent(
            items: Self.items(3),
            lineup: lineup,
            depth: Self.depth,
            look: look
        )
        #expect(floor > bare + 40)
        let overlay = try Self.shown(lineup, axis: need, look: look)
        #expect(overlay.scrollGeom?.maxOffset == 0)
        let cell = overlay.lineupView.frame
        #expect(cell.minX >= 0 && cell.maxX <= need)
        // One point less no longer holds the run.
        let tight = try Self.shown(lineup, axis: need - 1, look: look)
        #expect(tight.scrollRun.map { $0.total > $0.viewport } == true)
    }

    @Test("a lineup alone redraws the bar, and none hides the cell")
    func redrawn() throws {
        let overlay = try Self.shown(Self.lineup("1"))
        let last = try #require(overlay.lastShown)
        overlay.show(
            items: last.items,
            lineup: Self.lineup("2"),
            strip: last.strip,
            style: last.style,
            stateMarkColors: last.stateMarkColors
        )
        #expect(overlay.lineupView.lineup.name == "2")
        overlay.show(
            items: last.items,
            strip: last.strip,
            style: last.style,
            stateMarkColors: last.stateMarkColors
        )
        #expect(overlay.lineupView.isHidden)
        #expect(overlay.lineupDivider.isHidden)
    }

    @Test("the whole cell is one button, and a click lists")
    func clickLists() throws {
        let overlay = try Self.shown(Self.lineup())
        let view = overlay.lineupView
        let menus = BarContextMenus()
        var asked: [BarHit] = []
        menus.rows = {
            asked.append($0)
            return [.action("Mail") {}]
        }
        overlay.contextMenus = menus
        let actions = SpaceBarGlyphActions()
        var opened: [NSView] = []
        actions.present = { opened.append($1) }
        view.glyphActions = actions
        view.layoutSubtreeIfNeeded()
        let mid = CGPoint(x: view.frame.midX, y: view.frame.midY)
        #expect(view.hitTest(mid) === view)
        #expect(view.accessibilityRole() == .button)
        #expect(view.accessibilityPerformPress())
        #expect(asked == [.lineupList])
        #expect(opened == [view])
        let press = try #require(
            NSEvent.mouseEvent(
                with: .leftMouseDown,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 1
            )
        )
        view.mouseUp(with: press)
        #expect(opened.count == 1, "a release with no press")
        view.mouseDown(with: press)
        #expect(opened.count == 1, "opens on the release")
        view.mouseUp(with: press)
        #expect(opened.count == 2)
        _ = view.menu(for: press)
        #expect(asked.last == .lineup)
    }

    @Test("hovering peeks the lineup's name, leaving closes it")
    func hoverPeeks() throws {
        let overlay = try Self.shown(Self.lineup("Mail"))
        let actions = SpaceBarGlyphActions()
        let peek = BarPeek(menus: NotificationCenter())
        peek.schedule = { _, _ in }
        actions.peek = peek
        overlay.lineupView.glyphActions = actions
        overlay.lineupView.setHovered(true)
        #expect(peek.pending?.source == .lineup("Mail"))
        #expect(peek.pending?.view === overlay.lineupView)
        // A new name under a resting pointer is a new peek.
        overlay.lineupView.configure(
            Self.lineup("Work"),
            horizontal: true,
            style: Self.look()
        )
        overlay.lineupView.setHovered(true)
        #expect(peek.pending?.source == .lineup("Work"))
        overlay.lineupView.setHovered(false)
        #expect(peek.pending == nil)
    }
}
