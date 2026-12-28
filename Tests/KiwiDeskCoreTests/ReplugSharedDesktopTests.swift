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
    /// Docked, `Comms` and `Docs` on the second screen, which shows
    /// `shown`; the focus is in `Code` on the main one.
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

    /// On the built-in alone the user switched Desktop, and the Space
    /// it showed goes home to the LG: the built-in shows what the
    /// Desktop filed for it, not what it showed on the other one.
    @Test("a screen that stayed takes its memory where its Space left")
    func stayingScreenTakesItsMemory() throws {
        var desk = desk(.mainOwnDesktop)
        defer { desk.reset() }
        let core = try docked(desk, showing: "Docs")
        desk.current = 1
        desk.connect(core, docked: true)
        core.handleDesktopChange()
        try desk.go(core, to: "Comms")
        try desk.go(core, to: "Browse")
        desk.current = 0
        desk.connect(core, docked: true)
        core.handleDesktopChange()
        let on = { (id: DisplayID) in
            core.state.workspaces.activeSpace(on: id)
        }
        #expect(on(desk.lg.id) == SpaceID("Code"))
        #expect(on(desk.builtIn.id) == SpaceID("Docs"))
        desk.unplug(core)
        desk.current = 1
        desk.connect(core, docked: false)
        core.handleDesktopChange()
        try desk.go(core, to: "Browse")
        try desk.replug(core, order: .settledFirst)
        #expect(on(desk.lg.id) == SpaceID("Browse"))
        #expect(on(desk.builtIn.id) == SpaceID("Comms"))
    }

    private static let first = DesktopKey.identity(
        DesktopIdentity(raw: "SHARED-10")
    )
    private static let second = DesktopKey.identity(
        DesktopIdentity(raw: "SHARED-11")
    )

    /// Screens 1 to 3 with two Spaces each, on Desktop 10 of two.
    private func threeScreens() -> (KiwiCore, [Display]) {
        let core = makeAuthorityCore()
        let displays = (1...3).map {
            authorityDisplay(UInt32($0), "D\($0)", x: CGFloat($0 * 100))
        }
        connectAuthority(core, displays)
        core.desktopMemory.readDisplayUUID = { "UUID-\($0.raw)" }
        core.desktopMemory.topology.pinnedMainUUID = "UUID-1"
        pin(core, current: 10)
        for space in 1...6 {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(
                SpaceID(space),
                to: DisplayID(UInt32((space + 1) / 2))
            )
        }
        core.state.workspaces.activate(SpaceID(1))
        return (core, displays)
    }

    private func pin(_ core: KiwiCore, current: UInt64) {
        core.desktopMemory.topology.pinnedActiveSpace = current
        core.desktopMemory.topology.pinnedSpaces = [10, 11].map {
            authoritySpace(
                $0,
                display: "Main",
                current: $0 == current,
                identity: DesktopIdentity(raw: "SHARED-\($0)")
            )
        }
    }

    /// The second screen is pulled while the third, just back, still
    /// shows the resolve's default.
    @Test("another screen's unplug files no default of an owed one")
    func unplugBesideAnOwedScreen() {
        let (core, displays) = threeScreens()
        let filed = ["3/1": SpaceID(1), "3/2": SpaceID(3), "3/3": SpaceID(6)]
        core.desktopMemory.areaSpaces[Self.first] = filed
        _ = core.noteScreens(for: .displaysChanged(Array(displays[..<2])))
        _ = core.noteScreens(for: .displaysChanged(displays))
        _ = core.noteScreens(
            for: .displaysChanged([displays[0], displays[2]])
        )
        #expect(core.desktopMemory.areaSpaces[Self.first] == filed)
    }

    /// The unplug's report lands ahead of the switch's own.
    @Test("an unplug files under the Desktop the screens showed")
    func unplugAheadOfASwitch() {
        let (core, displays) = threeScreens()
        _ = core.noteScreens(for: .displaysChanged(displays))
        core.desktopMemory.shownDesktops = ["Main": Self.first]
        pin(core, current: 11)
        _ = core.noteScreens(for: .displaysChanged([displays[0]]))
        #expect(core.desktopMemory.areaSpaces[Self.first]?.count == 3)
        #expect(core.desktopMemory.areaSpaces[Self.second] == nil)
    }

    /// Left from a full-screen Space, whose filing names no Desktop.
    @Test("an unplug after full screen files under no other Desktop")
    func unplugAfterFullScreen() {
        let (core, displays) = threeScreens()
        _ = core.noteScreens(for: .displaysChanged(displays))
        core.desktopMemory.shownDesktops = [:]
        core.desktopMemory.settledSpaces = ["Main": 12]
        pin(core, current: 11)
        _ = core.noteScreens(for: .displaysChanged([displays[0]]))
        #expect(core.desktopMemory.areaSpaces.isEmpty)
    }

    /// Split at this screen count alone, so what it showed names no
    /// such area.
    @Test("an area new with the return takes its memory")
    func newAreaTakesItsMemory() {
        let (core, displays) = threeScreens()
        core.desktopMemory.areaSpaces[Self.first] = ["3/2": SpaceID(4)]
        core.showSharedReturn(
            ReturnedScreens(
                uuids: ["UUID-3"],
                shown: [:],
                wallAt: core.wallClock()
            ),
            arriving: Self.first,
            except: core.state.workspaces.placement(of: SpaceID(1))
        )
        #expect(
            core.state.workspaces.activeSpace(on: displays[1].id)
                == SpaceID(4)
        )
    }

    /// While the third screen was away the user picked another Space
    /// on the second, which still lays out there.
    @Test("a screen that stayed keeps the Space the user has there")
    func stayingScreenKeepsItsSpace() {
        let (core, displays) = threeScreens()
        core.desktopMemory.areaSpaces[Self.first] = [
            "3/2": SpaceID(3), "3/3": SpaceID(6),
        ]
        core.state.workspaces.show(SpaceID(4), on: displays[1].id)
        core.showSharedReturn(
            ReturnedScreens(
                uuids: ["UUID-3"],
                shown: core.state.workspaces.shownByPlacement,
                wallAt: core.wallClock()
            ),
            arriving: Self.first,
            except: core.state.workspaces.placement(of: SpaceID(1))
        )
        let on = { (id: DisplayID) in
            core.state.workspaces.activeSpace(on: id)
        }
        #expect(on(displays[1].id) == SpaceID(4))
        #expect(on(displays[2].id) == SpaceID(6))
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
