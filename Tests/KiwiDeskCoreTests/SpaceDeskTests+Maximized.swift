import AppKit
import Testing

@testable import KiwiDeskCore

/// A maximized window in a Space's picture (#4528).
extension SpaceDeskTests {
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

    @Test("A Maximize that follows focus fills with the window asked for")
    func maximizeFollows() throws {
        let core = makeCore("bsp", count: 3)
        core.tiler.settings.maximize.followFocus = true
        core.execute("toggle_maximized")
        #expect(core.state.workspaces[space]?.maximized?.follows == true)
        let probed = try desk(core, focusing: 1)
        #expect(try shown(probed, 1) == Self.bounds)
        #expect(try shown(probed, 3) != Self.bounds)
        #expect(
            core.state.workspaces[space]?.maximized?.window == WindowID(3)
        )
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
        core.execute("toggle_maximized")
        core.execute("focus_space", args: [.string("2")])
        // The focus in use opens a plate, so it has to be elsewhere.
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(9),
                    pid: 900_709,
                    appName: "App 9",
                    frame: CGRect(x: 90, y: 90, width: 500, height: 400)
                )
            )
        )
        core.state.workspaces.focus(WindowID(9), in: "2")
        // Learned last: a pass asks at the cell and may forget it.
        core.tiler.boundLearner.bounds[WindowID(2)] = .init(width: [
            .init(asked: 720, answered: 1000),
            .init(asked: 700, answered: 1000),
        ])
        #expect(core.state.workspaces[space]?.maximized != nil)
        #expect(try shown(desk(core), 2) == Self.bounds)
        // Without its Maximize the same window is a plate.
        core.state.workspaces.withSpace(space) { $0.maximized = nil }
        guard case .plate = place(try desk(core), 2) else {
            throw Missing()
        }
    }
}
