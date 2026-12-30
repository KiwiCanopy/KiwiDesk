import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Save as new profile… after renames mixed with other edits (#4441):
/// the page's own profile gets the edits under the names its file has,
/// and the new one what the page shows.
extension SpaceRenameReachTests {
    private static let added = "com.example.added"

    private func rules(_ model: SettingsModel, _ profile: String)
        -> [String: SpaceID]
    {
        model.encodedReach?.appRules.resolved(for: profile) ?? [:]
    }

    /// Each chord of `profile` that shows a Space, with the Space's Lua.
    private func chords(_ model: SettingsModel, _ profile: String)
        -> Set<String>
    {
        Set(
            (model.encodedReach?.keyLayers.rows(for: profile) ?? [])
                .filter { SpaceLuaArg.target(of: $0.binding.lua) != nil }
                .map { "\($0.binding.combo) \($0.binding.lua)" }
        )
    }

    private static let six = KeyBinding(
        combo: "ctrl+alt+6",
        lua: focus("6"),
        kind: .navigation
    )

    @Test("a rule added for the renamed Space keeps each its name")
    func copyOfAnAddedRule() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.appRules[Self.added] = "Five"
        model.saveAsNewProfile(named: "Copy")
        #expect(rules(model, "Work") == [Self.app: "5", Self.added: "5"])
        #expect(
            rules(model, "Copy") == [Self.app: "Five", Self.added: "Five"]
        )
        #expect(held(model, "Home") == all("5"))
    }

    @Test("so it does where two Spaces traded names")
    func copyOfASwap() throws {
        let model = try makeModel(
            work: ["1", "5", "6"],
            home: ["1", "5", "6"],
            beside: [Self.six]
        )
        #expect(model.renameSpace(from: "5", to: "T"))
        #expect(model.renameSpace(from: "6", to: "5"))
        #expect(model.renameSpace(from: "T", to: "6"))
        model.config.appRules[Self.added] = "5"
        model.saveAsNewProfile(named: "Copy")
        #expect(rules(model, "Work") == [Self.app: "5", Self.added: "6"])
        #expect(rules(model, "Copy") == [Self.app: "6", Self.added: "5"])
        let stored: Set = [
            "ctrl+alt+5 \(Self.focus("5"))", "ctrl+alt+6 \(Self.focus("6"))",
        ]
        #expect(chords(model, "Work") == stored)
        #expect(chords(model, "Home") == stored)
        #expect(
            chords(model, "Copy") == [
                "ctrl+alt+5 \(Self.focus("6"))",
                "ctrl+alt+6 \(Self.focus("5"))",
            ]
        )
    }

    /// The files may hold either kind of row.
    @Test(
        "two Spaces onto one name leave the page's profile both keys",
        arguments: [KeyBinding.Kind.navigation, .custom]
    )
    func copyOfTwoOntoOne(_ kind: KeyBinding.Kind) throws {
        var six = Self.six
        six.kind = kind
        let model = try makeModel(
            work: ["1", "5", "6"],
            kind: kind,
            beside: [six]
        )
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.removeSpace("Five")
        #expect(model.renameSpace(from: "6", to: "Five"))
        let shown = Set(
            model.config.layers[0].bindings.map { "\($0.combo) \($0.lua)" }
        )
        #expect(shown.count == 1)
        model.saveAsNewProfile(named: "Copy")
        #expect(
            chords(model, "Work") == [
                "ctrl+alt+5 \(Self.focus("5"))",
                "ctrl+alt+6 \(Self.focus("6"))",
            ]
        )
        #expect(chords(model, "Copy") == shown)
    }

    @Test("a split gesture and a key sequence are renamed whole")
    func copyOfPartedEntries() throws {
        let run = LuaAction(lua: Self.focus("5"), kind: .custom)
        let split = GestureAction.split(
            GestureSplit(arms: [.left: run, .right: run])
        )
        let steps = ["a", "b"].map {
            KeyBinding(combo: $0, lua: Self.focus("5"), kind: .navigation)
        }
        let tree = KeyBinding(
            combo: "ctrl+alt+g",
            kind: .sequence,
            steps: steps
        )
        let model = try makeModel(gesture: split, beside: [tree])
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.saveAsNewProfile(named: "Copy")
        let reach = try #require(model.encodedReach)
        let key = model.gestureReachKey(Self.click)
        for (name, space) in [("Work", "5"), ("Home", "5"), ("Copy", "Five")] {
            let twice = [Self.focus(space), Self.focus(space)]
            #expect(
                reach.gestures.resolved(key, for: name)?.luaBodies == twice,
                "\(name)"
            )
            let row = reach.keyLayers.rows(for: name).first {
                $0.binding.isSequence
            }
            #expect(
                row?.binding.endKeys.map(\.binding.lua) == twice,
                "\(name)"
            )
        }
    }

    /// The name the rule was given by hand is another Space's than the
    /// one the rename gave it.
    @Test("a rule set by hand to a name in between stays shared")
    func handEditAcrossRenames() throws {
        let model = try makeModel(
            work: ["1", "5", "6"],
            home: ["1", "5", "6"]
        )
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(model.renameSpace(from: "6", to: "5"))
        #expect(model.renameSpace(from: "5", to: "Six"))
        model.config.appRules[Self.app] = "Six"
        for name in ["Work", "Home"] {
            #expect(held(model, name).first == "Six", "\(name)")
        }
        // The titled rule beside it had no hand on it.
        #expect(held(model, "Work")[1] == "Five")
        #expect(held(model, "Home")[1] == "5")
    }

    @Test("a Save that lost the files says so")
    func giveNeedsTheFiles() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        let entries = try #require(model.takeRenamesBack())
        #expect(held(model, "Work") == all("5"))
        try FileManager.default.removeItem(at: model.core.guiConfigStore.url)
        #expect(!model.giveRenamed(entries, to: "Work"))
        #expect(model.giveRenamed(nil, to: "Work"))
    }
}
