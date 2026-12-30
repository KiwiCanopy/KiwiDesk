import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A shortcut a command sets while Settings has unsaved edits is drawn
/// on its Built-in row, as a fresh load draws it (#4518).
@Suite("an outside shortcut under a draft is filed (#4518)", .serialized)
@MainActor
struct OutsideRowFilingTests {
    private static let focus = "KiwiDesk.focus_space(\"6\")"

    private func makeModel(
        _ rows: [KeyBinding] = []
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("6")]
        config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: rows)
        ]
        try core.guiConfigStore.save(config)
        try core.profiles.save(
            Profile(
                name: "Work",
                monitorSets: [MonitorSet(monitors: [])],
                spaces: config.spaces,
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    /// Runs the verb and lays its write under the draft.
    private func run(
        _ model: SettingsModel,
        _ verb: String,
        _ args: [String]
    ) {
        let answer = model.core.execute(
            verb,
            args: args.map(JSONValue.string)
        )
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(model.isDirty)
        model.adoptRuleKeep()
    }

    /// The draft and its saved side hold what a second page, opened on
    /// the same files with no draft, holds.
    private func expectAsLoaded(_ model: SettingsModel) {
        let fresh = makeTestModel(core: model.core)
        fresh.reload()
        #expect(model.cleanConfig.layers == fresh.config.layers)
        #expect(model.config.layers == fresh.config.layers)
    }

    @Test("a set shortcut is on its Built-in row, new or moved")
    func setUnderADraft() throws {
        let model = try makeModel()
        model.config.settings.gapsGlobal.inner.horizontal += 7
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "6"])
        let row = try #require(model.config.layers[0].bindings.first)
        #expect(row.combo == "control+option+9")
        #expect(row.lua == Self.focus)
        #expect(row.kind == .navigation)
        #expect(row.label == "Go to Space 6")
        expectAsLoaded(model)
        // The write is no edit of the draft's.
        model.config.settings.gapsGlobal.inner.horizontal -= 7
        #expect(!model.isDirty)
    }

    @Test("under an unsaved rename the row has the page's name")
    func setUnderARename() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "6", to: "Six"))
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "6"])
        let row = try #require(model.config.layers[0].bindings.first)
        #expect(row.lua == "KiwiDesk.focus_space(\"Six\")")
        #expect(row.kind == .navigation)
        #expect(row.label == "Go to Space Six")
    }

    @Test("a set sequence key is filed inside its sequence")
    func sequenceUnderADraft() throws {
        let model = try makeModel()
        model.config.settings.gapsGlobal.inner.horizontal += 7
        run(
            model,
            "shortcut.set_sequence_key",
            ["ctrl+alt+space", "w", "focus_space", "6"]
        )
        let tree = try #require(model.config.layers[0].bindings.first)
        let step = try #require(tree.steps?.first)
        #expect(step.kind == .navigation)
        #expect(step.label == "Go to Space 6")
        expectAsLoaded(model)
    }

    @Test("a step set under an unsaved rename has the page's name")
    func sequenceUnderARename() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "6", to: "Six"))
        run(
            model,
            "shortcut.set_sequence_key",
            ["ctrl+alt+space", "w", "focus_space", "6"]
        )
        let tree = try #require(model.config.layers[0].bindings.first)
        let step = try #require(tree.steps?.first)
        #expect(step.lua == "KiwiDesk.focus_space(\"Six\")")
        #expect(step.label == "Go to Space Six")
    }

    @Test("two Spaces that traded names keep each its own row")
    func setUnderASwap() throws {
        let model = try makeModel()
        model.renameSpace(from: "6", to: "spare")
        model.renameSpace(from: "1", to: "6")
        model.renameSpace(from: "spare", to: "1")
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "6"])
        let row = try #require(model.config.layers[0].bindings.first)
        #expect(row.lua == "KiwiDesk.focus_space(\"1\")")
        #expect(row.label == "Go to Space 1")
        #expect(
            model.cleanConfig.layers[0].bindings.map(\.label)
                == ["Go to Space 6"]
        )
    }

    @Test("a second key is filed once the first is removed outside")
    func secondKeyTakesTheRow() throws {
        let model = try makeModel([
            KeyBinding(combo: "control+option+6", lua: Self.focus),
            KeyBinding(combo: "control+option+9", lua: Self.focus),
        ])
        let kinds = model.config.layers[0].bindings.map(\.kind)
        try #require(kinds == [.navigation, .custom])
        model.config.settings.gapsGlobal.inner.horizontal += 7
        run(model, "shortcut.remove", ["ctrl+alt+6"])
        let rows = model.config.layers[0].bindings
        #expect(rows.map(\.combo) == ["control+option+9"])
        #expect(rows.map(\.kind) == [.navigation])
        expectAsLoaded(model)
    }

    @Test("a draft's own Lua row a command moves is filed")
    func draftRowIsFiled() throws {
        let model = try makeModel()
        model.config.layers[0].bindings = [
            KeyBinding(combo: "control+option+7", lua: Self.focus)
        ]
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "6"])
        let row = try #require(model.config.layers[0].bindings.first)
        #expect(row.combo == "control+option+9")
        #expect(row.kind == .navigation)
    }

    @Test("a binding open in its well stays there")
    func openBindingStays() throws {
        let own = KeyBinding(combo: "control+option+7", lua: Self.focus)
        let model = try makeModel()
        model.config.layers[0].bindings = [own]
        model.openLuaWell(own.id)
        try #require(model.nav.luaWell?.id == own.id)
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "1"])
        let rows = model.config.layers[0].bindings
        #expect(rows.first { $0.id == own.id }?.kind == .custom)
        #expect(rows.first { $0.id != own.id }?.kind == .navigation)
        // Closed, the next write files it.
        model.closeLuaWell()
        run(model, "shortcut.remove", ["ctrl+alt+9"])
        #expect(model.config.layers[0].bindings.map(\.kind) == [.navigation])
    }

    @Test("a sequence key open in its well stays there")
    func openStepStays() throws {
        let step = KeyBinding(combo: "w", lua: Self.focus)
        var tree = KeyBinding(combo: "control+option+space", lua: "")
        tree.steps = [step]
        let model = try makeModel()
        model.config.layers[0].bindings = [tree]
        model.openLuaWell(step.id)
        try #require(model.nav.luaWell?.id == step.id)
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "1"])
        let row = try #require(model.shortcutRow(step.id))
        #expect(row.kind == .custom)
    }

    @Test("a stored row open in its well leaves no edit behind")
    func openStoredRowIsNoEdit() throws {
        let model = try makeModel([
            KeyBinding(combo: "control+option+6", lua: Self.focus),
            KeyBinding(combo: "control+option+9", lua: Self.focus),
        ])
        model.openLuaWell(model.config.layers[0].bindings[1].id)
        model.config.settings.gapsGlobal.inner.horizontal += 7
        run(model, "shortcut.remove", ["ctrl+alt+6"])
        model.config.settings.gapsGlobal.inner.horizontal -= 7
        #expect(!model.isDirty)
    }

    @Test("a Space deleted and put back leaves no edit behind")
    func restoredSpaceIsNoEdit() throws {
        let model = try makeModel()
        model.removeSpace(SpaceID("6"))
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "6"])
        #expect(model.config.layers[0].bindings.map(\.kind) == [.navigation])
        model.config.restoreSpace(SpaceID("6"), from: model.cleanConfig)
        #expect(model.config.layers == model.cleanConfig.layers)
        #expect(!model.isDirty)
    }

    @Test("a Space added and taken back leaves no edit behind")
    func addedSpaceIsNoEdit() throws {
        let model = try makeModel()
        model.config.spaces.append(SpaceID("7"))
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "7"])
        model.removeSpace(SpaceID("7"))
        #expect(model.config.layers == model.cleanConfig.layers)
        #expect(!model.isDirty)
    }

    @Test("a Space renamed, deleted and put back leaves no edit behind")
    func renamedThenDeletedIsNoEdit() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "6", to: "Six"))
        model.removeSpace(SpaceID("Six"))
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "6"])
        let row = try #require(
            model.config.layers[0].bindings.first
        )
        #expect(row.lua == "KiwiDesk.focus_space(\"Six\")")
        #expect(row.kind == .navigation)
        model.config.spaces = model.cleanConfig.spaces.map {
            $0 == SpaceID("6") ? SpaceID("Six") : $0
        }
        #expect(model.renameSpace(from: "Six", to: "6"))
        #expect(model.config.layers == model.cleanConfig.layers)
    }

    /// The row being typed in takes no chord from a command, which
    /// Cancel would throw away with it (#4521).
    @Test(
        "Cancel on a new binding leaves a command's shortcut",
        arguments: ["", "control+option+9"],
        [true, false]
    )
    func cancelKeepsTheShortcut(chord: String, same: Bool) throws {
        let model = try makeModel()
        let typed = same ? Self.focus : "print(1)"
        let new = KeyBinding(kind: .custom)
        model.config.layers[0].bindings = [new]
        model.openLuaWell(new.id, isNew: true)
        model.writeLuaWell(\.lua, typed, of: new.id)
        model.config.layers[0].bindings[0].combo = chord
        run(model, "shortcut.set", ["ctrl+alt+9", "focus_space", "6"])
        #expect(model.shortcutRow(new.id)?.combo == "")
        #expect(model.shortcutRow(new.id)?.lua == typed)
        model.cancelLuaWell()
        let rows = model.config.layers[0].bindings
        #expect(rows.map(\.combo) == ["control+option+9"])
        #expect(rows.map(\.lua) == [Self.focus])
        #expect(!model.isDirty)
    }

    @Test("a shortcut on Lua of one's own stays a Lua row")
    func ownLuaStays() throws {
        let own = KeyBinding(combo: "alt+j", lua: "print(1)")
        let model = try makeModel()
        model.config.settings.gapsGlobal.inner.horizontal += 7
        var files = try #require(model.core.guiConfigStore.load())
        files.layers[0].bindings = [own]
        try model.core.guiConfigStore.save(files)
        model.adoptRuleKeep()
        #expect(model.config.layers[0].bindings.map(\.kind) == [.custom])
        expectAsLoaded(model)
    }
}
