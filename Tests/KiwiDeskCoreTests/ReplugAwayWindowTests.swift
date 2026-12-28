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
    private func docked(_ desk: ReplugDesk) throws -> KiwiCore {
        let core = try desk.undocked(on: "Code")
        try desk.replug(core, order: .settledFirst)
        #expect(core.state.workspaces.display(of: "Docs") == desk.lg.id)
        let builtIn = desk.builtIn
        core.windowServer.readWindowBounds = { _ in builtIn.frame }
        core.desktopMemory.readScreen = {
            $0 == builtIn.frame ? builtIn.id : nil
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
        let core = try docked(desk)
        desk.unplug(core)
        try desk.replug(core, order: .settledFirst) {
            let id = desk.window(of: "Docs")
            if hidden {
                core.handle(.windowHidden(id))
            } else {
                vanish(id, in: core)
            }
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
