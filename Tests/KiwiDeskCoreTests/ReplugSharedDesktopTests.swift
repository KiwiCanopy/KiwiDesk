import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// An unplug and a return under a shared Desktop (#4423): the screen
/// back shows what it showed there, not the profile's first Space,
/// which the next switch would file over its memory.
@Suite("Replug on a shared Desktop (#4423)", .serialized)
@MainActor
struct ReplugSharedDesktopTests {
    /// Docked with the LG main, `Comms` and `Docs` on the built-in,
    /// which shows `shown`; the focus is in `Code` on the LG.
    private func docked(
        _ desk: ReplugDesk,
        showing shown: String
    ) throws -> KiwiCore {
        let core = try desk.undocked(on: "Code")
        try desk.replug(core, order: .settledFirst)
        try desk.go(core, to: shown)
        try desk.go(core, to: "Code")
        return core
    }

    private func desk(_ topology: ReplugDesk.Topology) -> ReplugDesk {
        var desk = ReplugDesk()
        desk.shared = true
        desk.topology = topology
        let other = topology == .secondary ? desk.lg : desk.builtIn
        let main = topology == .secondary ? desk.builtIn : desk.lg
        desk.pins = [
            "Comms": other.fingerprint, "Docs": other.fingerprint,
            "Code": main.fingerprint, "Browse": main.fingerprint,
        ]
        return desk
    }

    @Test(
        "the screen back shows the Space it showed",
        arguments: ["Docs", "Comms"]
    )
    func secondReturns(shown: String) throws {
        let desk = desk(.secondary)
        defer { desk.reset() }
        let core = try docked(desk, showing: shown)
        let on = { core.state.workspaces.activeSpace(on: desk.lg.id) }
        #expect(on() == SpaceID(shown))
        desk.unplug(core)
        try desk.replug(core, order: .settledFirst)
        #expect(on() == SpaceID(shown))
        #expect(core.state.workspaces.activeSpace == SpaceID("Code"))
    }

    /// Back within the settle, the screen shows the resolve's default
    /// for a moment; a second unplug there must not file it.
    @Test("a screen still owed its memory files nothing")
    func owedScreenFilesNothing() throws {
        let desk = desk(.secondary)
        defer { desk.reset() }
        let core = try docked(desk, showing: "Docs")
        desk.unplug(core)
        let key = try #require(core.desktopMemory.areaSpaces.keys.first)
        let filed = core.desktopMemory.areaSpaces[key]
        #expect(filed?.values.contains(SpaceID("Docs")) == true)
        desk.connect(core, docked: true)
        core.handle(.displaysChanged([desk.builtIn, desk.lg]))
        core.state.workspaces.show(SpaceID("Comms"), on: desk.lg.id)
        desk.unplug(core)
        #expect(core.desktopMemory.areaSpaces[key] == filed)
    }

    /// The user went to a Space of the screen that came back.
    @Test("the focused Space outranks the returned screen's memory")
    func focusOutranksMemory() throws {
        let desk = desk(.secondary)
        defer { desk.reset() }
        let core = try docked(desk, showing: "Docs")
        desk.unplug(core)
        try desk.go(core, to: "Comms")
        try desk.replug(core, order: .settledFirst)
        #expect(core.state.workspaces.activeSpace == SpaceID("Comms"))
        #expect(
            core.state.workspaces.activeSpace(on: desk.lg.id)
                == SpaceID("Comms")
        )
    }
}
