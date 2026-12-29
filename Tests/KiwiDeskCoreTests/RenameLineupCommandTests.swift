import Foundation
import Testing

@testable import KiwiDeskCore

/// `rename_lineup` and `move_lineup` (#4362): the profile's own
/// lineups, live and in the file alike.
@Suite("Renaming and moving a lineup by verb (#4362)", .serialized)
@MainActor
struct RenameLineupCommandTests {
    private let toWork = "KiwiDesk.focus_lineup(\"Work\")"

    private func lineup(_ name: String, count: Int = 1) throws -> Lineup {
        try #require(
            Lineup(
                name: name,
                count: count,
                cells: [ScreenSlotKey(count: count, number: 1)!: "1"]
            )
        )
    }

    /// Work, Dock (two screens), Home and Mail stored in "Work".
    private func managed() throws -> KiwiCore {
        let core = try KeepFixture.core()
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: "control+option+m", lua: toWork)]
            )
        ]
        config.gesture = LayerGestures(
            defaultLayer: GestureMap([
                GestureKey(.tap4): .bound(.run(LuaAction(lua: toWork)))
            ])
        )
        try core.guiConfigStore.save(config)
        var profile = try core.profiles.read(name: "Work")
        profile.lineups = [
            try lineup("Work"), try lineup("Dock", count: 2),
            try lineup("Home"), try lineup("Mail"),
        ]
        try core.profiles.write(profile)
        KeepFixture.load("Work", core)
        try #require(core.lineups.stored.count == 4)
        return core
    }

    private func run(
        _ core: KiwiCore,
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        core.execute(command, args: args)
    }

    private func names(_ core: KiwiCore) throws -> [String]? {
        try core.profiles.read(name: "Work").lineups?.map(\.name)
    }

    @Test("a rename reaches the file, live and the shortcuts")
    func rename() throws {
        let core = try managed()
        let reply = run(
            core,
            "rename_lineup",
            [.string("Work"), .string("Office")]
        )
        #expect(
            reply == .ok(.object(["rule_profiles": .array([.string("Work")])]))
        )
        let after = ["Office", "Dock", "Home", "Mail"]
        #expect(try names(core) == after)
        #expect(core.lineups.stored.map(\.name) == after)
        #expect(
            core.guiConfigStore.load()?.layers.first?.bindings.map(\.lua)
                == ["KiwiDesk.focus_lineup(\"Office\")"]
        )
    }

    @Test("the running gesture shows the new name")
    func liveGesture() throws {
        let core = try managed()
        let key = GestureKey(.tap4)
        func live() -> GestureEntry? {
            core.mouse.gestures.base[KeyLayer.defaultName].entries[key]
        }
        try #require(live() == .bound(.run(LuaAction(lua: toWork))))
        #expect(
            run(core, "rename_lineup", [.string("Work"), .string("Office")])
                .isSuccess
        )
        let lua = "KiwiDesk.focus_lineup(\"Office\")"
        #expect(live() == .bound(.run(LuaAction(lua: lua))))
    }

    /// Every one-screen lineup here is fully shown, so the one shown
    /// last is the current one by name alone.
    @Test("the lineup shown last stays the current one")
    func trailFollows() throws {
        let core = try managed()
        core.lineupHistory.willShow("Mail")
        core.settleLineup()
        try #require(core.lineupHistory.current == "Mail")
        #expect(
            run(core, "rename_lineup", [.string("Mail"), .string("Post")])
                .isSuccess
        )
        #expect(core.lineupHistory.current == "Post")
        #expect(core.lineupHistory.lastShown == "Post")
    }

    @Test("a refused rename changes nothing")
    func refusals() throws {
        let core = try managed()
        let made = run(
            core,
            "define_lineup",
            [.string("Lua"), .object(["1/1": .string("1")])]
        )
        try #require(made.isSuccess)
        for (old, new) in [
            ("Work", "Home"), ("Work", "Lua"), ("Lua", "Office"),
            ("Nope", "Office"), ("Work", " "),
        ] {
            let reply = run(
                core,
                "rename_lineup",
                [.string(old), .string(new)]
            )
            #expect(!reply.isSuccess, "\(old) to \(new)")
        }
        core.settingsLink.isDraftDirty = { true }
        #expect(
            run(core, "rename_lineup", [.string("Work"), .string("Office")])
                == .fail(KiwiCore.unsavedDraft)
        )
        #expect(try names(core) == ["Work", "Dock", "Home", "Mail"])
    }

    /// `new_lineup` needs two areas, so this desk has two screens.
    @Test("a temporary lineup is neither renamed nor moved")
    func temporaryRefuses() throws {
        let core = try HeldSpaceDesk().docked()
        try core.guiConfigStore.save(GuiConfig())
        try #require(core.isGuiManaged)
        try #require(run(core, "new_lineup", []).isSuccess)
        let made = try #require(core.lineups.temporary.first?.name)
        let name = JSONValue.string(made)
        #expect(
            !run(core, "rename_lineup", [name, .string("Office")]).isSuccess
        )
        #expect(!run(core, "move_lineup", [name, .number(1)]).isSuccess)
        #expect(core.lineups.temporary.map(\.name) == [made])
    }

    @Test("an unsaved Settings draft never refuses a move")
    func draftAllowsMove() throws {
        let core = try managed()
        core.settingsLink.isDraftDirty = { true }
        #expect(
            run(core, "move_lineup", [.string("Mail"), .number(1)]) == .ok()
        )
    }

    @Test("a move counts the lineups of its own screen count")
    func move() throws {
        let core = try managed()
        #expect(
            run(core, "move_lineup", [.string("Mail"), .number(1)]) == .ok()
        )
        let after = ["Mail", "Dock", "Work", "Home"]
        #expect(try names(core) == after)
        #expect(core.lineups.stored.map(\.name) == after)
        #expect(
            run(core, "move_lineup", [.string("Mail"), .number(4)])
                == .fail("expected a position from 1 to 3")
        )
        #expect(try names(core) == after)
    }
}
