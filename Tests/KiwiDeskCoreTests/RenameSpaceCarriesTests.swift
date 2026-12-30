import Foundation
import Testing

@testable import KiwiDeskCore

/// What a renamed Space takes along (#4362), store by store: each is
/// lost in silence where the rename forgets it.
@Suite("What a renamed Space takes along (#4362)", .serialized)
@MainActor
struct RenameSpaceCarriesTests {
    private let desk = HeldSpaceDesk()
    private let mail = SpaceID("mail")
    private let three = SpaceID(3)

    /// Docked and GUI-managed, "desk" naming Space 3 as its fallback,
    /// in a lineup and in a setting of its own.
    private func managed() throws -> KiwiCore {
        let core = try desk.docked()
        try core.guiConfigStore.save(GuiConfig())
        var profile = try core.profiles.read(name: "desk")
        profile.fallbackSpace = three
        let second = try #require(ScreenSlotKey(count: 2, number: 2))
        let work = Lineup(name: "Work", count: 2, cells: [second: three])
        profile.lineups = [try #require(work)]
        profile.settings.placementOverride[three] = .last
        try core.profiles.write(profile)
        core.execute("load_profile", args: [.string("desk")])
        try #require(core.isGuiManaged)
        try #require(core.lineups.stored.count == 1)
        try #require(core.tiler.settings.placementOverride[three] == .last)
        return core
    }

    private func rename(_ core: KiwiCore) -> CommandResponse {
        core.execute("rename_space", args: [.string("3"), .string("mail")])
    }

    @Test("the file's fallback, lineups and settings name it")
    func fileFollows() throws {
        let core = try managed()
        #expect(rename(core).isSuccess)
        let stored = try core.profiles.read(name: "desk")
        #expect(stored.fallbackSpace == mail)
        #expect(stored.lineups?.first?.cells.values.map(\.self) == [mail])
        #expect(stored.settings.placementOverride[mail] == .last)
        #expect(stored.settings.placementOverride[three] == nil)
    }

    @Test("live settings and lineups name it, and gui.json lists it")
    func liveFollows() throws {
        let core = try managed()
        #expect(rename(core).isSuccess)
        #expect(core.tiler.settings.placementOverride[mail] == .last)
        #expect(core.tiler.settings.placementOverride[three] == nil)
        #expect(
            core.lineups.stored.first?.cells.values.map(\.self) == [mail]
        )
        let listed = try #require(core.guiConfigStore.load()).spaces
        #expect(listed.contains(mail))
        #expect(!listed.contains(three))
    }

    /// Space 4 is not the first on its screen, which an area with
    /// nothing noted would show.
    @Test("a Space shown on the other screen stays shown there")
    func staysShown() throws {
        let core = try managed()
        let four = SpaceID(4)
        core.execute("focus_space", args: [.string("4")])
        core.execute("focus_space", args: [.string("1")])
        let dell = desk.dell.id
        try #require(core.state.workspaces.display(of: three) == dell)
        try #require(core.state.workspaces.activeSpace(on: dell) == four)
        core.renameLiveSpaces([four: mail])
        #expect(core.state.workspaces.activeSpace(on: dell) == mail)
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
    }

    @Test("a Space not shown stays on its screen")
    func staysPlaced() throws {
        let core = try managed()
        core.execute("focus_space", args: [.string("3")])
        let four = SpaceID(4)
        let placement = try #require(
            core.state.workspaces.placement(of: four)
        )
        try #require(!core.state.workspaces.visibleSpaces.contains(four))
        core.renameLiveSpaces([four: mail])
        #expect(core.state.workspaces.placement(of: mail) == placement)
    }

    /// The debt would take the shortcuts the rename has rewritten.
    @Test("a rename owes no shortcut drop")
    func owesNoDrop() throws {
        let core = try managed()
        core.execute("create_space", args: [.string("9")])
        let nine = SpaceID(9)
        var config = try #require(core.guiConfigStore.load())
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "control+option+m",
                        lua: "KiwiDesk.focus_space(\"9\")"
                    )
                ]
            )
        ]
        try core.guiConfigStore.save(config)
        core.renameLiveSpaces([nine: mail])
        #expect(core.state.workspaces[mail] != nil)
        #expect(core.state.owedShortcutDrops.isEmpty)
    }

    /// The load puts "desk"'s own windows back in Space 3, so the hold
    /// stands only for one that opened there since.
    @Test("a window held for a gone screen goes home to the renamed Space")
    func heldWindowComesHome() throws {
        let core = try managed()
        core.handle(.displaysChanged([desk.builtIn]))
        let held = try #require(
            core.state.heldSpaces.first { $0.value.name == three }?.key
        )
        let late = WindowID(99)
        core.state.windows.upsert(desk.window(99))
        core.state.workspaces.add(late, to: held)
        core.execute("load_profile", args: [.string("desk")])
        try #require(core.profiles.currentName == "desk")
        let homes = core.state.heldSpaces.values.map(\.name)
        try #require(homes.contains(three))
        #expect(rename(core).isSuccess)
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        #expect(core.state.workspaces.space(of: late) == mail)
    }

    @Test("a gui.json that does not read refuses before any write")
    func unreadableRefuses() throws {
        let core = try managed()
        try Data("{".utf8).write(to: core.guiConfigStore.url)
        try #require(core.isGuiManaged)
        #expect(!rename(core).isSuccess)
        let stored = try core.profiles.read(name: "desk")
        #expect(stored.orderedSpaces.contains(three))
        #expect(core.state.workspaces[three] != nil)
    }
}
