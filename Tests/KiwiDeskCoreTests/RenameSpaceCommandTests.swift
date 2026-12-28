import Foundation
import Testing

@testable import KiwiDeskCore

/// `rename_space` and `move_space` (#4362) on the held-Space desk:
/// the live Space takes the name with everything it has, the files
/// follow, and a refusal writes nothing.
@Suite("Renaming and moving a Space by verb (#4362)", .serialized)
@MainActor
struct RenameSpaceCommandTests {
    private let desk = HeldSpaceDesk()
    private let mail = SpaceID("mail")

    /// Docked and GUI-managed, with a rule, a shortcut and a gesture
    /// naming Space 3 in the shared base.
    private func managed() throws -> KiwiCore {
        let core = try desk.docked()
        let lua = "KiwiDesk.focus_space(\"3\")"
        var config = GuiConfig()
        config.appRules = ["com.a": SpaceID(3)]
        config.titledAppRules = ["com.b:Inbox": SpaceID(3)]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: "control+option+m", lua: lua)]
            )
        ]
        config.gesture = LayerGestures(
            defaultLayer: GestureMap([
                GestureKey(.tap4): .bound(.run(LuaAction(lua: lua)))
            ])
        )
        try core.guiConfigStore.save(config)
        core.execute("load_profile", args: [.string("desk")])
        try #require(core.isGuiManaged)
        try #require(core.state.appRules["com.a"] == SpaceID(3))
        return core
    }

    private func rename(
        _ core: KiwiCore,
        _ old: String,
        _ new: String
    ) -> CommandResponse {
        core.execute("rename_space", args: [.string(old), .string(new)])
    }

    @Test("the live Space keeps its windows, place, screen and focus")
    func liveSpaceKeepsAll() throws {
        let core = try managed()
        core.execute("focus_space", args: [.string("3")])
        let before = try #require(core.state.workspaces[SpaceID(3)])
        let placement = core.state.workspaces.placement(of: SpaceID(3))
        #expect(rename(core, "3", "mail").isSuccess)
        let after = try #require(core.state.workspaces[mail])
        #expect(after.windows == before.windows)
        #expect(after.mode == before.mode)
        #expect(after.focused == before.focused)
        #expect(core.state.workspaces[SpaceID(3)] == nil)
        #expect(core.state.workspaces.activeSpace == mail)
        #expect(core.state.workspaces.placement(of: mail) == placement)
        #expect(
            core.state.workspaces.allSpaces.map(\.id)
                == [SpaceID(1), SpaceID(2), mail, SpaceID(4)]
        )
    }

    @Test("the profile's file takes the name with its pin")
    func fileTakesTheName() throws {
        let core = try managed()
        let pins = try core.profiles.read(name: "desk").spaceMonitorMap
        #expect(rename(core, "3", "mail").isSuccess)
        let stored = try core.profiles.read(name: "desk")
        #expect(
            stored.orderedSpaces
                == [SpaceID(1), SpaceID(2), mail, SpaceID(4)]
        )
        #expect(stored.spaceModes[mail] == .bsp)
        #expect(stored.spaceModes[SpaceID(3)] == nil)
        #expect(
            stored.spaceMonitorMap == pins.renaming([SpaceID(3): mail])
        )
        #expect(stored.spaceMonitorMap != pins)
    }

    @Test("rules, shortcuts and gestures follow, and the answer says where")
    func reachFollows() throws {
        let core = try managed()
        let reply = rename(core, "3", "mail")
        #expect(reply.isSuccess)
        let reached = reply.data?.objectValue?["rule_profiles"]?.arrayValue
        #expect(reached?.contains(.string("desk")) == true)
        // As the renamed profile resolves them: which other profile
        // follows a shared one is the reach encoder's (#4441).
        let files = try #require(core.ruleReachSnapshot())
        #expect(files.appRules.resolved(for: "desk")["com.a"] == mail)
        #expect(
            files.titledAppRules.resolved(for: "desk")["com.b:Inbox"] == mail
        )
        let lua = "KiwiDesk.focus_space(\"mail\")"
        #expect(
            files.storedKeyLayers(for: "desk").first?.bindings.map(\.lua)
                == [lua]
        )
        let run = GestureEntry.bound(.run(LuaAction(lua: lua)))
        let key = GestureKey(.tap4)
        let stored = RuleReachTable.gestureMap(
            over: files.gestures.resolved(for: "desk"),
            shortcutBase: files.gestureShortcutBase
        )
        #expect(stored[KeyLayer.defaultName].entries[key] == run)
        // Live, without a reload.
        #expect(core.state.appRules["com.a"] == mail)
        #expect(
            core.state.titledAppRules.space(app: "com.b", title: "Inbox")
                == mail
        )
        let live = core.mouse.gestures.base[KeyLayer.defaultName]
        #expect(live.entries[key] == run)
    }

    @Test("an unkept change stays live and out of the file")
    func unkeptStaysUnkept() throws {
        let core = try managed()
        core.execute("set_min_window_size", args: [.number(321)])
        try #require(core.tiler.settings.minWindowSizes.stack == 321)
        #expect(rename(core, "3", "mail").isSuccess)
        let stored = try core.profiles.read(name: "desk")
        #expect(stored.settings.minWindowSizes.stack != 321)
        #expect(core.tiler.settings.minWindowSizes.stack == 321)
    }

    /// The files a refusal may not touch.
    private func files(_ core: KiwiCore) throws -> [Data] {
        let base = core.configDirectory
        return try [
            Data(contentsOf: core.guiConfigStore.url),
            Data(
                contentsOf: base.appendingPathComponent("profiles/desk.json")
            ),
        ]
    }

    @Test(
        "a refused rename writes nothing",
        arguments: [
            ("3", "4"), ("3", "  "), ("nope", "mail"), ("9", "mail"),
            ("", "mail"),
        ]
    )
    func refusals(_ old: String, _ new: String) throws {
        let core = try managed()
        core.execute("create_space", args: [.string("9")])
        try #require(core.isTemporary(SpaceID(9)))
        let before = try files(core)
        let live = core.state.workspaces.allSpaces.map(\.id)
        #expect(!rename(core, old, new).isSuccess)
        #expect(try files(core) == before)
        #expect(core.state.workspaces.allSpaces.map(\.id) == live)
    }

    @Test("an unsaved Settings draft refuses a rename, never a move")
    func draftRefuses() throws {
        let core = try managed()
        core.settingsLink.isDraftDirty = { true }
        let before = try files(core)
        let reply = rename(core, "3", "mail")
        #expect(reply == .fail(KiwiCore.unsavedDraft))
        #expect(try files(core) == before)
        #expect(core.state.workspaces[SpaceID(3)] != nil)
        let moved = core.execute(
            "move_space",
            args: [.string("3"), .number(1)]
        )
        #expect(moved.isSuccess)
    }

    @Test("a swap of two names moves no window between the Spaces")
    func swap() throws {
        let core = try managed()
        let three = core.state.workspaces[SpaceID(3)]?.windows
        let four = core.state.workspaces[SpaceID(4)]?.windows
        try #require(three != four)
        core.renameLiveSpaces([
            SpaceID(3): SpaceID(4), SpaceID(4): SpaceID(3),
        ])
        #expect(core.state.workspaces[SpaceID(4)]?.windows == three)
        #expect(core.state.workspaces[SpaceID(3)]?.windows == four)
        #expect(
            core.state.workspaces.allSpaces.map(\.id)
                == [1, 2, 4, 3].map { SpaceID($0) }
        )
    }

    @Test("a move counts the profile's own Spaces, a temporary one aside")
    func move() throws {
        let core = try managed()
        core.execute("create_space", args: [.string("9")])
        let reply = core.execute(
            "move_space",
            args: [.string("4"), .number(2)]
        )
        #expect(reply == .ok())
        let order = [1, 4, 2, 3].map { SpaceID($0) }
        #expect(try core.profiles.read(name: "desk").orderedSpaces == order)
        let live = core.state.workspaces.allSpaces.map(\.id)
        #expect(live.filter { $0 != SpaceID(9) } == order)
        #expect(live.contains(SpaceID(9)))
    }

    @Test("a position outside the list is refused", arguments: [0, 5, -1])
    func moveOutside(_ position: Int) throws {
        let core = try managed()
        let before = try files(core)
        let reply = core.execute(
            "move_space",
            args: [.string("4"), .number(Double(position))]
        )
        #expect(reply == .fail("expected a position from 1 to 4"))
        #expect(try files(core) == before)
    }
}
