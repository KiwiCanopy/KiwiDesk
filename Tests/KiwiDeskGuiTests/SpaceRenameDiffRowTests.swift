import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Space's rename is one row in the change list (#4435): every
/// other row, and every ↺, reads the baseline under the draft's names.
@Suite("A Space's rename is one diff row (#4435)", .serialized)
@MainActor
struct SpaceRenameDiffRowTests {
    let one = SpaceID("1")
    let two = SpaceID("2")
    let five = SpaceID("Five")
    let mail = "com.example.mail"
    let words = "Shortcuts and rules \u{00B7} "

    /// Work is loaded and edited; each of `others` is stored with the
    /// Spaces given; where `ownLayers` names some, the shortcuts are
    /// theirs and none is shared.
    func makeModel(
        others: [String: [SpaceID]] = [:],
        ownLayers: Set<String> = []
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [one, two]
        config.appRules = [mail: one]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    binding("ctrl+alt+1", "KiwiDesk.focus_space(\"1\")"),
                    binding(
                        "ctrl+alt+shift+1",
                        "KiwiDesk.move_to_space(\"1\")"
                    ),
                    binding("ctrl+alt+2", "KiwiDesk.focus_space(\"2\")"),
                ]
            )
        ]
        var shared = config
        if !ownLayers.isEmpty { shared.layers[0].bindings = [] }
        try core.guiConfigStore.save(shared)
        func stored(_ name: String, _ spaces: [SpaceID]) -> Profile {
            var profile = profile(name, spaces)
            if ownLayers.contains(name) {
                profile.layers = KeyLayerOverride(layers: config.layers)
            }
            return profile
        }
        try core.profiles.save(stored("Work", [one, two]))
        for (name, spaces) in others {
            try core.profiles.write(stored(name, spaces))
        }
        let model = makeTestModel(core: core)
        model.reload()
        // The Spaces and their modes are the profile's alone, outside
        // the reach tables the reload read.
        model.config.spaces = [one, two]
        model.config.spaceModes = [one: .monocle]
        model.cleanConfig = model.config
        #expect(rows(model).isEmpty)
        return model
    }

    func binding(_ combo: String, _ lua: String) -> KeyBinding {
        KeyBinding(combo: combo, lua: lua, kind: .navigation, label: "")
    }

    func profile(_ name: String, _ spaces: [SpaceID]) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: spaces,
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    func rows(_ model: SettingsModel) -> [SettingsDiffRow] {
        SettingsDiffRowSource.rows(for: model)
    }

    func row(
        _ key: SettingKey,
        _ model: SettingsModel
    ) throws -> SettingsDiffRow {
        let found = rows(model).filter { $0.key == key }
        #expect(found.count == 1, "\(found.map(\.label))")
        return try #require(found.first)
    }

    let name = SettingKey.spaces(.spacesName)

    @Test("a rename and all it carries is one row, counted once")
    func oneRow() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: one, to: five))
        let all = rows(model)
        #expect(all.map(\.key) == [name], "\(all.map(\.label))")
        let row = try #require(all.first)
        #expect(row.label == "Space name · Five")
        #expect(row.oldValue == "1")
        #expect(row.newValue == "Five")
        #expect(row.reach == nil)
        #expect(model.isDirty)
        #expect(model.draftChangeCount == 1)
    }

    /// A chain is one rename, from the saved name to the last.
    @Test("a Space renamed twice is one row from its saved name")
    func chain() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: SpaceID("Mail"))
        model.renameSpace(from: SpaceID("Mail"), to: five)
        let row = try row(name, model)
        #expect(row.oldValue == "1")
        #expect(row.newValue == "Five")
        #expect(rows(model).count == 1)
    }

    /// #4441: with the old name held nowhere else, the shared
    /// shortcuts change for everyone.
    @Test("the row names the profiles whose shortcuts follow")
    func reachIsNamed() throws {
        let model = try makeModel(others: ["Home": [SpaceID("9")]])
        model.renameSpace(from: one, to: five)
        #expect(rows(model).count == 1, "\(rows(model).map(\.label))")
        #expect(try row(name, model).reach == "\(words)All profiles")
    }

    /// Away still has Space 1, so the shared shortcuts stay as they
    /// are; Home has its own, and no Space 1 any more.
    @Test("where some profiles follow, the row names them")
    func someFollow() throws {
        let model = try makeModel(
            others: ["Away": [one], "Home": [SpaceID("9")]],
            ownLayers: ["Work", "Home"]
        )
        model.renameSpace(from: one, to: five)
        #expect(rows(model).count == 1, "\(rows(model).map(\.label))")
        let reach = try #require(try row(name, model).reach)
        #expect(reach.hasPrefix(words))
        #expect(reach.contains("Work") && reach.contains("Home"))
        #expect(!reach.contains("Away"))
    }

    /// #4441: Home still has Space 1, so nothing of Home's moves.
    @Test("a profile that keeps the old Space is not named")
    func holderIsNotNamed() throws {
        let model = try makeModel(others: ["Home": [one]])
        model.renameSpace(from: one, to: five)
        #expect(rows(model).count == 1, "\(rows(model).map(\.label))")
        #expect(try row(name, model).reach == nil)
    }

    @Test("the row's ↺ takes the rename back whole")
    func revertTakesItBack() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        let row = try row(name, model)
        #expect(model.canRevert(row))
        model.revert(row)
        #expect(model.config == model.cleanConfig)
        #expect(rows(model).isEmpty)
        #expect(!model.isDirty)
    }

    @Test("no ↺ while another Space holds the old name")
    func blockedWhileTheNameIsTaken() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        model.config.spaces.append(one)
        #expect(!model.canRevert(try row(name, model)))
        // The Space added under it is new, and its own ↺ frees the name.
        let added = try row(.spaces(.spaceList), model)
        #expect(added.instance == "1")
        model.revert(added)
        #expect(model.config.spaces == [five, two])
        #expect(model.canRevert(try row(name, model)))
    }

    @Test("a shortcut edited after the rename is a row of its own")
    func editedShortcut() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        model.config.layers[0].bindings[0].combo = "ctrl+alt+5"
        #expect(rows(model).count == 2, "\(rows(model).map(\.label))")
        model.revert(try row(.shortcuts(.layers), model))
        let back = model.config.layers[0].bindings[0]
        #expect(back.combo == "ctrl+alt+1")
        #expect(back.lua == "KiwiDesk.focus_space(\"Five\")")
        #expect(rows(model).map(\.key) == [name])
    }

    /// The register's writers copy the baseline by Space name.
    @Test("another ↺ brings its value back under the new name")
    func otherRevertsKeepTheName() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        model.config.spaceModes[five] = .grid
        model.config.appRules[mail] = two
        #expect(rows(model).count == 3, "\(rows(model).map(\.label))")
        let mode = try row(.spaces(.spaceModes), model)
        #expect(mode.instance == "Five")
        model.revert(mode)
        #expect(model.config.spaceModes == [five: .monocle])
        model.revert(try row(.appRules(.appRules), model))
        #expect(model.config.appRules == [mail: five])
        #expect(rows(model).map(\.key) == [name])
    }

    @Test("a reorder's ↺ keeps the new name")
    func reorderKeepsTheName() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        model.config.spaces = [two, five]
        model.revert(try row(.spaces(.spaceList), model))
        #expect(model.config.spaces == [five, two])
        #expect(rows(model).map(\.key) == [name])
    }

    @Test("a swap is two rows, and either ↺ takes both back")
    func swap() throws {
        for instance in ["1", "2"] {
            let model = try makeModel()
            let spare = SpaceID("spare")
            model.renameSpace(from: one, to: spare)
            model.renameSpace(from: two, to: one)
            model.renameSpace(from: spare, to: two)
            // Now to Space 1, which was 2: an edit of its own.
            model.config.layers[0].bindings[2].combo = "ctrl+alt+9"
            let names = rows(model).filter { $0.key == name }
            #expect(rows(model).count == 3, "\(rows(model).map(\.label))")
            #expect(Set(names.compactMap(\.oldValue)) == ["1", "2"])
            let row = try #require(names.first { $0.instance == instance })
            #expect(model.canRevert(row))
            #expect(!model.revertTakesGroup(row))
            let other = instance == "1" ? "2" : "1"
            #expect(
                model.revertCompanions(row)
                    == ["Space name \u{00B7} \(other)"]
            )
            model.revert(row)
            #expect(model.config.spaces == [one, two])
            #expect(model.config.spaceModes == [one: .monocle])
            #expect(model.draftLog.spaces.names.isEmpty)
            let left = rows(model)
            #expect(left.map(\.key) == [.shortcuts(.layers)])
            let edited = model.config.layers[0].bindings[2]
            #expect(edited.combo == "ctrl+alt+9")
            #expect(edited.lua == "KiwiDesk.focus_space(\"2\")")
        }
    }

    @Test("an open chain gives its ↺ back once the name is free")
    func openChain() throws {
        let model = try makeModel()
        model.renameSpace(from: two, to: SpaceID("7"))
        model.renameSpace(from: one, to: two)
        let names = rows(model)
        #expect(names.map(\.key) == [name, name])
        let blocked = try #require(names.first { $0.instance == "7" })
        let free = try #require(names.first { $0.instance == "2" })
        #expect(!model.canRevert(blocked))
        #expect(model.canRevert(free))
        model.revert(free)
        #expect(model.canRevert(try row(name, model)))
    }

    /// The Save reads no rename onto a stored Space's name either
    /// (`spaceRenamesToCarry`).
    @Test("a rename onto a deleted Space's name folds nothing, others do")
    func ontoADeletedName() throws {
        let model = try makeModel()
        let three = SpaceID("3")
        model.config.spaces.append(three)
        model.cleanConfig = model.config
        model.removeSpace(two)
        model.renameSpace(from: one, to: two)
        model.renameSpace(from: three, to: five)
        #expect(try row(name, model).instance == "Five")
        #expect(try row(.spaces(.spaceList), model).instance == "1")
    }

    @Test("a Space renamed, then deleted, lists as one only deleted")
    func renamedThenDeleted() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        model.removeSpace(five)
        // Its shortcuts and rule stay, and list under neither name.
        let deleted = try makeModel()
        deleted.removeSpace(one)
        #expect(rows(model).map(\.label) == rows(deleted).map(\.label))
        #expect(rows(model).allSatisfy { $0.instance == "1" })
        let removed = try row(.spaces(.spaceList), model)
        #expect(removed.label == "Spaces \u{00B7} 1")
        model.revert(removed)
        #expect(model.config == model.cleanConfig)
        #expect(model.draftLog.spaces.names.isEmpty)
    }

    @Test("a rename taken back by hand leaves no row")
    func renamedBack() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        model.renameSpace(from: five, to: one)
        #expect(rows(model).isEmpty)
        #expect(model.draftChangeCount == 0)
    }
}
