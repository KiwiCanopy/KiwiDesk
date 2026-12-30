import Foundation
import Testing

@testable import KiwiDeskCore

/// A rename by verb reaches what a Settings Save of it reaches (#4441,
/// #4442): the shared rule, shortcut and gesture follow only where no
/// other profile has the old name.
@Suite("A rename by verb beside another profile (#4441)", .serialized)
@MainActor
struct RenameSharedCommandTests {
    struct Verb: Sendable, CustomTestStringConvertible {
        var command: String
        var old: String
        var new: String
        var lua: @Sendable (String) -> String
        var testDescription: String { command }
    }

    nonisolated private static let verbs = [
        Verb(command: "rename_space", old: "1", new: "One") {
            "KiwiDesk.focus_space(\"\($0)\")"
        },
        Verb(command: "rename_lineup", old: "Desk", new: "Office") {
            "KiwiDesk.focus_lineup(\"\($0)\")"
        },
    ]

    private let key = GestureKey(.tap4)

    /// Work, loaded, and Home, over one shared rule, shortcut and gesture
    /// that name what `verb` renames; Home has it too where `isHeld`.
    private func core(_ verb: Verb, isHeld: Bool) throws -> KiwiCore {
        let core = try KeepFixture.core()
        let lua = verb.lua(verb.old)
        var config = GuiConfig()
        config.appRules = ["com.a": "1"]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: "control+option+m", lua: lua)]
            )
        ]
        config.gesture = LayerGestures(
            defaultLayer: GestureMap([key: .bound(.run(LuaAction(lua: lua)))])
        )
        try core.guiConfigStore.save(config)
        let desk = try #require(
            Lineup(
                name: "Desk",
                count: 1,
                cells: [ScreenSlotKey(count: 1, number: 1)!: "1"]
            )
        )
        var work = try core.profiles.read(name: "Work")
        work.lineups = [desk]
        try core.profiles.write(work)
        var home = KeepFixture.profile("Home")
        if isHeld {
            home.lineups = [desk]
        } else {
            home.spaces = ["2"]
            home.spaceModes = ["2": .bsp]
        }
        try core.profiles.write(home)
        KeepFixture.load("Work", core)
        return core
    }

    private func gesture(_ core: KiwiCore) -> String? {
        guard case .run(let action)? = core.mouse.gestures.resolved[key]
        else { return nil }
        return action.lua
    }

    @Test(
        "another profile with the old name keeps the shared entries",
        arguments: verbs,
        [true, false]
    )
    func sharedEntries(_ verb: Verb, isHeld: Bool) throws {
        let core = try core(verb, isHeld: isHeld)
        try #require(gesture(core) == verb.lua(verb.old))
        let reply = core.execute(
            verb.command,
            args: [.string(verb.old), .string(verb.new)]
        )
        let reached = isHeld ? ["Work"] : ["Home", "Work"]
        #expect(
            reply
                == .ok(
                    .object([
                        "rule_profiles": .array(reached.map { .string($0) })
                    ])
                )
        )
        let files = try #require(core.ruleReachSnapshot())
        let names = ["Work": verb.new, "Home": isHeld ? verb.old : verb.new]
        for (profile, name) in names {
            #expect(
                files.storedKeyLayers(for: profile).flatMap(\.bindings)
                    .map(\.lua) == [verb.lua(name)],
                "\(profile)"
            )
            if verb.command == "rename_space" {
                #expect(
                    files.appRules.resolved(for: profile)["com.a"]
                        == SpaceID(name),
                    "\(profile)"
                )
            }
        }
        // Live, and as a load of Home reads the files again.
        #expect(gesture(core) == verb.lua(verb.new))
        KeepFixture.load("Home", core)
        #expect(gesture(core) == names["Home"].map(verb.lua))
    }
}
