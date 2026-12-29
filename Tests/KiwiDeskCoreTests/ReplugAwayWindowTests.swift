import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The display report's half of #4451, through the real handler: a
/// window that is away while its screen is unplugged and plugged in
/// again returns to its own Space on that screen.
@Suite("Replug with an away window (#4451)", .serialized)
@MainActor
struct ReplugAwayWindowTests {
    /// Where the compositor has `Docs`, and how often it was asked.
    /// `park` is a lone built-in's park corner: it lies on the LG
    /// once that is back, until macOS moves the window.
    private final class Compositor {
        var parked = false
        var reads = 0
        static let park = CGRect(x: 1727, y: 1069, width: 1708, height: 985)
    }

    private func desk(shared: Bool) -> ReplugDesk {
        var desk = ReplugDesk(topology: .secondary, shared: shared)
        desk.pins = [
            "Docs": desk.lg.fingerprint, "Comms": desk.lg.fingerprint,
            "Code": desk.builtIn.fingerprint,
            "Browse": desk.builtIn.fingerprint,
        ]
        return desk
    }

    /// Docked in `Code` on the built-in, `Docs` on the LG. macOS puts
    /// every window of the LG on the built-in at the unplug.
    private func docked(
        _ desk: ReplugDesk,
        _ compositor: Compositor = Compositor()
    ) throws -> KiwiCore {
        let core = try desk.undocked(on: "Code")
        try desk.replug(core, order: .settledFirst)
        #expect(core.state.workspaces.display(of: "Docs") == desk.lg.id)
        let builtIn = desk.builtIn
        let lg = desk.lg.id
        let docs = desk.window(of: "Docs")
        core.windowServer.readWindowBounds = { id in
            if id == docs { compositor.reads += 1 }
            return compositor.parked ? Compositor.park : builtIn.frame
        }
        core.desktopMemory.readScreen = {
            $0 == builtIn.frame ? builtIn.id : lg
        }
        return core
    }

    private func arrive(
        _ core: KiwiCore,
        _ desk: ReplugDesk
    ) -> SpaceID? {
        let id = desk.window(of: "Docs")
        core.state.arrivalDisplay = desk.builtIn.id
        core.state.apply(
            .windowCreated(ManagedWindow(id: id, pid: 1, appName: "Docs"))
        )
        return core.state.workspaces.space(of: id)
    }

    private func leave(_ core: KiwiCore, _ desk: ReplugDesk) {
        core.state.apply(
            .windowDestroyed(desk.window(of: "Docs"), wasMinimized: false)
        )
    }

    @Test("away at the unplug", arguments: [true, false])
    func awayAtTheUnplug(shared: Bool) throws {
        let desk = desk(shared: shared)
        defer { desk.reset() }
        let core = try docked(desk)
        leave(core, desk)
        desk.unplug(core)
        let note = core.state.screenChangePlacements[desk.window(of: "Docs")]
        #expect(note?.homeLeft == true)
        #expect(note?.on == desk.builtIn.id)
        try desk.replug(core, order: .settledFirst)
        #expect(arrive(core, desk) == "Docs")
    }

    /// Its Space goes home with the report, the window with the
    /// settle's retile.
    @Test(
        "gone away before the replug settled",
        arguments: [true, false],
        [true, false]
    )
    func awayWhileSettling(shared: Bool, hidden: Bool) throws {
        let desk = desk(shared: shared)
        defer { desk.reset() }
        let compositor = Compositor()
        let core = try docked(desk, compositor)
        desk.unplug(core)
        compositor.parked = true
        try desk.replug(core, order: .settledFirst) {
            let id = desk.window(of: "Docs")
            if hidden {
                core.handle(.windowHidden(id))
            } else {
                vanish(id, in: core)
            }
            compositor.parked = false
        }
        #expect(arrive(core, desk) == "Docs")
    }

    @Test(
        "a Desktop move before the replug settled follows its screen",
        arguments: [true, false]
    )
    func movedWhileSettling(following: Bool) throws {
        let desk = desk(shared: true)
        defer { desk.reset() }
        let core = try docked(desk)
        desk.unplug(core)
        try desk.replug(core, order: .settledFirst) {
            let id = desk.window(of: "Docs")
            if following {
                core.eventLoop.eagerDepartureInFlight = (id, 99)
            } else {
                core.recordDesktopMoveDeparture(id, targetIsCurrent: false)
            }
            vanish(id, in: core)
            core.eventLoop.eagerDepartureInFlight = nil
        }
        #expect(arrive(core, desk) == "Code")
    }

    @Test("a window closed before the replug settled is not noted")
    func closedWhileSettling() throws {
        let desk = desk(shared: true)
        defer { desk.reset() }
        let core = try docked(desk)
        desk.unplug(core)
        try desk.replug(core, order: .settledFirst) {
            core.desktopMemory.readWindowSpace = { _ in .gone }
            core.handle(
                .windowDestroyed(desk.window(of: "Docs"), wasMinimized: false)
            )
        }
        #expect(core.state.screenChangePlacements.isEmpty)
    }

    /// Leaves with a Desktop no screen shows.
    private func vanish(_ id: WindowID, in core: KiwiCore) {
        core.desktopMemory.readWindowSpace = { _ in .hosted(99) }
        core.handle(.windowDestroyed(id, wasMinimized: false))
    }

    @Test("gone away while unplugged", arguments: [true, false])
    func awayWhileUnplugged(shared: Bool) throws {
        let desk = desk(shared: shared)
        defer { desk.reset() }
        let core = try docked(desk)
        desk.unplug(core)
        leave(core, desk)
        try desk.replug(core, order: .settledFirst)
        #expect(arrive(core, desk) == "Docs")
    }

    /// Its Desktop shown in between, so it leaves again from the
    /// park corner of a lone screen.
    @Test("shown while unplugged", arguments: [true, false])
    func shownWhileUnplugged(shared: Bool) throws {
        let desk = desk(shared: shared)
        defer { desk.reset() }
        let compositor = Compositor()
        let core = try docked(desk, compositor)
        leave(core, desk)
        desk.unplug(core)
        _ = arrive(core, desk)
        leave(core, desk)
        compositor.parked = true
        compositor.reads = 0
        try desk.replug(core, order: .settledFirst) {
            #expect(compositor.reads == 0)
            compositor.parked = false
        }
        #expect(compositor.reads > 0)
        #expect(arrive(core, desk) == "Docs")
    }

    @Test("back before the replug settled")
    func backWhileSettling() throws {
        let desk = desk(shared: true)
        defer { desk.reset() }
        let core = try docked(desk)
        desk.unplug(core)
        leave(core, desk)
        try desk.replug(core, order: .settledFirst) {
            _ = arrive(core, desk)
        }
        #expect(
            core.state.workspaces.space(of: desk.window(of: "Docs"))
                == "Docs"
        )
    }

    /// The load takes the settle's place, and macOS may still be
    /// moving windows, so it reads no screen either.
    @Test("a profile load in place of the settle")
    func supersededSettle() throws {
        let desk = desk(shared: true)
        defer { desk.reset() }
        let compositor = Compositor()
        let core = try docked(desk, compositor)
        desk.unplug(core)
        leave(core, desk)
        compositor.parked = true
        compositor.reads = 0
        desk.connect(core, docked: true)
        core.handle(.displaysChanged([desk.builtIn, desk.lg]))
        try #require(core.monitorSettlePending)
        core.execute("load_profile", args: [.string("Desk")])
        #expect(!core.monitorSettlePending)
        #expect(compositor.reads == 0)
        compositor.parked = false
        #expect(arrive(core, desk) == "Docs")
    }

    /// One screen swapped for another changes no count, so its profile
    /// choice runs in the report's own turn, ahead of macOS's moves.
    @Test("a swap of screens reads nothing at its report")
    func sameCountChange() throws {
        let desk = desk(shared: true)
        defer { desk.reset() }
        let compositor = Compositor()
        let core = try docked(desk, compositor)
        leave(core, desk)
        desk.unplug(core)
        compositor.reads = 0
        desk.connect(core, docked: true)
        let lg = desk.lg
        PositionalDisplays.mainIDOverride = { lg.id }
        core.handle(.displaysChanged([lg]))
        #expect(!core.monitorSettlePending)
        #expect(compositor.reads == 0)
        let note = core.state.screenChangePlacements[desk.window(of: "Docs")]
        #expect(note?.open?.arrived == [lg.id])
    }

    @Test("a hidden app's window")
    func hidden() throws {
        let desk = desk(shared: true)
        defer { desk.reset() }
        let core = try docked(desk)
        core.state.apply(.windowHidden(desk.window(of: "Docs")))
        desk.unplug(core)
        try desk.replug(core, order: .settledFirst)
        #expect(arrive(core, desk) == "Docs")
    }

    @Test("a window the user moves after the replug follows its screen")
    func movedAfterwards() throws {
        let desk = desk(shared: true)
        defer { desk.reset() }
        let core = try docked(desk)
        leave(core, desk)
        desk.unplug(core)
        try desk.replug(core, order: .settledFirst)
        #expect(arrive(core, desk) == "Docs")
        leave(core, desk)
        #expect(arrive(core, desk) == "Code")
    }
}
