import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// One Space as the Space overview draws it (#4528), the shown one
/// and a hidden one alike: every member has a place, a hidden float
/// is never at its park, and a what-if focus moves nothing live.
@Suite(
    "Space desk (#4528)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct SpaceDeskTests {
    private static let bounds = CGRect(
        x: 0,
        y: 25,
        width: 1440,
        height: 800
    )
    private let space = SpaceID("1")

    /// `count` windows on Space 1 in `mode`, the last focused, and
    /// an empty Space 2.
    private func makeCore(
        _ mode: String,
        count: Int
    ) -> KiwiCore {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in Self.bounds }
        core.tiler.allScreenBounds = { [Self.bounds] }
        core.tiler.settings = core.tiler.settings.hidingEveryBar()
        core.execute("create_space", args: [.string("1")])
        core.execute("focus_space", args: [.string("1")])
        for raw in 1...count {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(raw)),
                        pid: pid_t(900_700 + raw),
                        appName: "App \(raw)",
                        frame: CGRect(x: 90, y: 90, width: 500, height: 400)
                    )
                )
            )
        }
        core.execute("create_space", args: [.string("2")])
        core.execute("set_mode", args: [.string("1"), .string(mode)])
        core.execute("set_min_window_size", args: [.number(300)])
        core.state.workspaces.focus(WindowID(UInt32(count)), in: space)
        core.retile(animated: false)
        return core
    }

    private func desk(
        _ core: KiwiCore,
        focusing focus: UInt32? = nil
    ) throws -> SpaceDesk {
        try #require(
            core.spaceDesk(of: space, focusing: focus.map { WindowID($0) })
        )
    }

    private func place(_ desk: SpaceDesk, _ id: UInt32) -> SpaceDesk.Place? {
        desk.windows.first { $0.id == WindowID(id) }?.place
    }

    private func shown(_ desk: SpaceDesk, _ id: UInt32) throws -> CGRect {
        guard case .shown(let frame) = place(desk, id) else {
            throw Missing()
        }
        return frame
    }

    private struct Missing: Error {}

    /// Scrolling aside, whose row runs on past the edges, and
    /// Floating, which places nothing.
    @Test(
        "A shown Space is drawn as it is placed",
        arguments: LayoutMode.allCases.filter {
            $0 != .scrolling && $0 != .floating
        }
    )
    func shownIsPlaced(mode: LayoutMode) throws {
        let core = makeCore(mode.rawValue, count: 3)
        let live = core.tiler.placedFrames(state: core.state)
        let desk = try desk(core)
        #expect(live.count == 3)
        for window in desk.windows {
            guard case .shown(let frame) = window.place else { continue }
            #expect(frame == live[window.id])
        }
        let last = try shown(desk, 3)
        #expect(last == live[WindowID(3)])
        #expect(desk.bounds == Self.bounds)
        #expect(desk.windows.last?.id == WindowID(3))
        #expect(desk.windows.last?.focused == true)
    }

    @Test("A Floating Space's windows stand where they are")
    func floatingStands() throws {
        let core = makeCore("floating", count: 3)
        let desk = try desk(core)
        #expect(desk.windows.count == 3)
        for window in desk.windows {
            // Where it is on its way to, no report being due here.
            let real = try #require(core.state.windows[window.id])
            #expect(window.place == .shown(core.wouldBeFrame(of: real)))
            #expect(window.floating)
        }
    }

    @Test("A hidden Space looks as it did when it was shown")
    func hiddenLooksShown() throws {
        let core = makeCore("bsp", count: 3)
        let before = try desk(core)
        core.execute("focus_space", args: [.string("2")])
        #expect(core.state.workspaces.activeSpace == "2")
        #expect(try desk(core) == before)
    }

    @Test("A run's hidden windows are behind, counted at its ends")
    func runHides() throws {
        let core = makeCore("stack", count: 6)
        let cover = try #require(core.tiler.runCovers[space])
        let desk = try desk(core)
        #expect(!cover.behind.isEmpty)
        for id in cover.behind.keys {
            #expect(place(desk, id.raw) == .behind)
        }
        #expect(desk.marks == OverflowMark.marks(of: cover))
    }

    /// The arrow step into a "+n": the hidden window comes into
    /// view, and the desk itself stays as it was.
    @Test("Focusing a hidden window draws it, and moves nothing")
    func whatIfFocus() throws {
        let core = makeCore("stack", count: 6)
        let mark = try #require(try desk(core).marks.first)
        let next = try #require(mark.windows.first)
        let focus = core.state.workspaces.lastFocused
        let cover = core.tiler.runCovers[space]
        let probed = try desk(core, focusing: next.raw)
        _ = try shown(probed, next.raw)
        #expect(probed.windows.last?.id == next)
        #expect(core.state.workspaces.lastFocused == focus)
        #expect(core.tiler.runCovers[space] == cover)
        #expect(try place(desk(core), next.raw) == .behind)
    }

    @Test("Monocle shows one window, the rest behind it")
    func monocle() throws {
        let core = makeCore("monocle", count: 3)
        let desk = try desk(core)
        _ = try shown(desk, 3)
        #expect(place(desk, 1) == .behind)
        #expect(place(desk, 2) == .behind)
        #expect(desk.marks.isEmpty)
        let probed = try self.desk(core, focusing: 1)
        _ = try shown(probed, 1)
        #expect(place(probed, 3) == .behind)
    }

    @Test("A Scrolling row runs past the Space's sides")
    func scrollingRunsOn() throws {
        let core = makeCore("scrolling", count: 6)
        let desk = try desk(core)
        let leads = try (1...6).map { try shown(desk, $0).minX }
        #expect(leads == leads.sorted())
        #expect(Set(leads).count == 6)
        #expect(try shown(desk, 1).maxX < Self.bounds.minX)
        #expect(desk.marks.isEmpty)
    }

    @Test("A vertical row hides what scrolled out, with its count")
    func verticalScrollingHides() throws {
        let core = makeCore("scrolling", count: 6)
        core.execute("scroll.set_orientation", args: [.string("vertical")])
        core.state.workspaces.focus(WindowID(6), in: space)
        core.retile(animated: false)
        let desk = try desk(core)
        #expect(place(desk, 1) == .behind)
        _ = try shown(desk, 6)
        let mark = try #require(desk.marks.first)
        #expect(desk.marks.count == 1)
        #expect(mark.end == .top)
        // Nearest the edge first, riding the shown window beside it.
        let hidden = desk.windows.filter { $0.place == .behind }.map(\.id)
        #expect(mark.windows == hidden.reversed())
        #expect(mark.anchor.raw == mark.windows[0].raw + 1)
        let up = try self.desk(core, focusing: 1)
        let below = try #require(up.marks.first)
        #expect(up.marks.count == 1)
        #expect(below.end == .bottom)
        #expect(below.windows.last == WindowID(6))
        #expect(below.windows == below.windows.sorted { $0.raw < $1.raw })
        #expect(below.anchor.raw == below.windows[0].raw - 1)
    }

    @Test("A plated window shows its cell, and opens when focused")
    func plated() throws {
        let core = makeCore("bsp", count: 2)
        core.tiler.boundLearner.bounds[WindowID(1)] = .init(width: [
            .init(asked: 720, answered: 1000),
            .init(asked: 700, answered: 1000),
        ])
        core.retile(animated: false)
        let desk = try desk(core)
        guard case .plate(let cell) = place(desk, 1) else {
            throw Missing()
        }
        #expect(cell.width < 1000)
        #expect(Self.bounds.contains(cell))
        let opened = try shown(self.desk(core, focusing: 1), 1)
        #expect(opened.width >= 1000)
    }

    /// Its state frame is the park corner while the Space is hidden.
    @Test(
        "A hidden Space's loose windows are where they belong",
        arguments: [false, true]
    )
    func hiddenFloats(floatingSpace: Bool) throws {
        let core = makeCore(floatingSpace ? "floating" : "bsp", count: 2)
        let id = WindowID(1)
        let home = CGRect(x: 200, y: 150, width: 500, height: 400)
        if !floatingSpace {
            core.state.setFloating(id, true)
        }
        core.execute("focus_space", args: [.string("2")])
        #expect(core.state.workspaces.activeSpace == "2")
        core.tiler.seedStash(id, frame: home)
        let corner = TilingEngine.stashFrame(
            home,
            in: Self.bounds,
            corner: .bottomRight
        )
        core.state.apply(.windowMoved(id, corner))
        #expect(try shown(desk(core), 1) == home)
        #expect(
            try desk(core).windows.first { $0.id == id }?.floating == true
        )
    }

    @Test("A float known only at the corner is centred")
    func strandedFloat() throws {
        let core = makeCore("floating", count: 1)
        let id = WindowID(1)
        let corner = TilingEngine.stashFrame(
            CGRect(x: 200, y: 150, width: 500, height: 400),
            in: Self.bounds,
            corner: .bottomRight
        )
        core.tiler.forgetStash(id)
        core.state.apply(.windowMoved(id, corner))
        let frame = try shown(desk(core), 1)
        #expect(!core.tiler.looksStashed(frame))
        #expect(Self.bounds.contains(frame))
    }

    @Test("A maximized window fills, and ends for another's focus")
    func maximized() throws {
        let core = makeCore("scrolling", count: 4)
        core.execute("toggle_maximized")
        #expect(try shown(desk(core), 4) == Self.bounds)
        core.tiler.settings.maximize.followFocus = false
        core.state.workspaces.withSpace(space) {
            $0.maximized?.follows = false
        }
        let probed = try desk(core, focusing: 3)
        #expect(try shown(probed, 4) != Self.bounds)
        #expect(core.state.workspaces[space]?.maximized != nil)
    }

    /// The desk raises it over the tiles, and a float keeps the focus.
    @Test("A maximized tile lies over the tiles, under a float")
    func maximizedOrder() throws {
        let core = makeCore("bsp", count: 4)
        core.state.workspaces.focus(WindowID(1), in: space)
        core.execute("toggle_maximized")
        core.state.setFloating(WindowID(4), true)
        core.state.workspaces.focus(WindowID(4), in: space)
        #expect(core.state.workspaces[space]?.maximized != nil)
        let desk = try desk(core)
        #expect(try shown(desk, 1) == Self.bounds)
        #expect(desk.windows.map(\.id.raw) == [2, 3, 1, 4])
    }

    /// Only a real float is centred when the corner is all it has.
    @Test("With tiling off a parked tile stays hidden")
    func tilingOff() throws {
        let core = makeCore("stack", count: 6)
        let hidden = try desk(core).windows.filter { $0.place == .behind }
        #expect(!hidden.isEmpty)
        let corner = TilingEngine.stashFrame(
            CGRect(x: 200, y: 150, width: 500, height: 400),
            in: Self.bounds,
            corner: .bottomRight
        )
        for window in hidden {
            core.state.apply(.windowMoved(window.id, corner))
        }
        core.execute("toggle_tiling")
        let off = try desk(core)
        for window in hidden {
            #expect(place(off, window.id.raw) == .behind)
        }
        _ = try shown(off, 6)
    }

    @Test("A maximized float is drawn where another's focus puts it")
    func maximizedFloat() throws {
        let core = makeCore("bsp", count: 3)
        let id = WindowID(3)
        core.state.setFloating(id, true)
        core.retile(animated: false)
        let home = try shown(desk(core), 3)
        core.execute("toggle_maximized")
        #expect(core.state.workspaces[space]?.maximized?.window == id)
        #expect(try shown(desk(core), 3) == Self.bounds)
        core.state.apply(.windowMoved(id, Self.bounds))
        #expect(try shown(desk(core, focusing: 1), 3) == home)
    }

    /// Its Space is not the one in use, so no plate opens there.
    @Test("A maximized window too big for its cell is no plate")
    func maximizedOverPlate() throws {
        let core = makeCore("bsp", count: 2)
        core.tiler.boundLearner.bounds[WindowID(2)] = .init(width: [
            .init(asked: 720, answered: 1000),
            .init(asked: 700, answered: 1000),
        ])
        core.execute("toggle_maximized")
        core.execute("focus_space", args: [.string("2")])
        #expect(core.state.workspaces[space]?.maximized != nil)
        #expect(try shown(desk(core), 2) == Self.bounds)
    }

    @Test("An unknown Space has no desk")
    func unknownSpace() {
        #expect(makeCore("bsp", count: 1).spaceDesk(of: "9") == nil)
    }
}
