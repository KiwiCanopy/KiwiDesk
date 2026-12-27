import Foundation
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Replace and × on a shortcut other profiles share (#4382), from the
/// draft to the files.
@Suite("a shared key taken or cleared (#4382)", .serialized)
@MainActor
struct SharedKeyTakenTests {
    private static let safari = KeyBinding(combo: "alt+s", lua: "print(1)")
    private static let mine = KeyBinding(combo: "alt+m", lua: "print(2)")
    private static let new = "print(3)"

    private func layer(_ rows: [KeyBinding]) -> KeyLayer {
        KeyLayer(name: KeyLayer.defaultName, bindings: rows)
    }

    private func profile(
        _ name: String,
        _ rows: [KeyBinding],
        removed: [String]
    ) -> Profile {
        var profile = Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings()
        )
        if !rows.isEmpty || !removed.isEmpty {
            profile.layers = KeyLayerOverride(
                layers: rows.isEmpty ? [] : [layer(rows)],
                removed: [KeyLayer.defaultName: removed]
            )
        }
        return profile
    }

    /// ⌥S is shared; Work is loaded, Home and Travel are stored.
    private func makeModel(
        work: [KeyBinding] = [],
        workLeavesOut: [String] = []
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = [layer([Self.safari])]
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Work", work, removed: workLeavesOut))
        for name in ["Home", "Travel"] {
            try core.profiles.write(profile(name, [], removed: []))
        }
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    /// The chords `name` runs `lua` on, as its file resolves them.
    private func chords(
        _ model: SettingsModel,
        _ name: String,
        _ lua: String = safari.lua
    ) throws -> [String] {
        let shared = model.core.guiConfigStore.load()?.layers ?? []
        let own = try model.core.profiles.read(name: name).layers
        return (own?.resolved(onto: shared) ?? shared).flatMap(\.bindings)
            .filter { $0.lua == lua }.map(\.combo)
    }

    private func save(_ model: SettingsModel) {
        model.updateActiveProfile()
        #expect(model.profileWarning == nil)
        #expect(!model.isDirty)
    }

    private func id(_ model: SettingsModel, _ lua: String = safari.lua)
        throws -> UUID
    {
        try #require(
            model.config.layers[0].bindings.first { $0.lua == lua }
        ).id
    }

    private func write(
        _ model: SettingsModel,
        _ id: UUID,
        _ combo: String
    ) throws {
        let at = try #require(
            model.config.layers[0].bindings.firstIndex { $0.id == id }
        )
        model.config.layers[0].bindings[at].combo = combo
    }

    /// The recorder's Replace: ⌥S recorded on the row `lua` runs.
    private func replace(
        _ model: SettingsModel,
        on lua: String,
        as combo: String = "alt+s"
    ) throws {
        let taker = try id(model, lua)
        let offer = RecorderPreflight.rejection(
            combo: combo,
            excluding: { $0.id == taker },
            bindings: Binding(
                get: { model.config.layers[0].bindings },
                set: { model.config.layers[0].bindings = $0 }
            ),
            config: model.config,
            release: model.releaseKey,
            commit: { try? write(model, taker, $0) }
        )
        try #require(offer).replace()
    }

    /// A row's × with `removal` answered, as the row's closures run it.
    private func clear(_ model: SettingsModel, _ removal: RuleRemoval) throws {
        let row = try id(model)
        model.recordKeyClear(row, removal)
        try write(model, row, "")
    }

    private func trash(_ model: SettingsModel) throws {
        let id = try id(model)
        let rows = model.config.layers[0].bindings
        let row = try #require(rows.first { $0.id == id })
        #expect(model.keyRemovalReach(row) == nil)
        // What the trash records when nothing asked.
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == id }
    }

    // MARK: - Replace

    @Test("Replace on an own row leaves the shared key in the others")
    func replaceKeepsTheOthers() throws {
        let model = try makeModel(work: [Self.mine])
        try replace(model, on: Self.mine.lua)
        #expect(try model.keyReach(id(model))?.users == ["Work"])
        save(model)
        #expect(try chords(model, "Work") == [""])
        #expect(try chords(model, "Work", Self.mine.lua) == ["alt+s"])
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    @Test("the emptied row's trash leaves the others alone too")
    func trashAfterReplace() throws {
        let model = try makeModel(work: [Self.mine])
        try replace(model, on: Self.mine.lua)
        try trash(model)
        // The row that took the chord moves on: the word stays.
        try write(model, id(model, Self.mine.lua), "alt+d")
        save(model)
        #expect(try chords(model, "Work").isEmpty)
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    @Test("a tick made before Replace does not take the key along")
    func earlierTick() throws {
        let model = try makeModel(work: [Self.mine])
        let row = try id(model).uuidString
        model.setAllProfiles(.key, row, false)
        model.setProfile(.key, row, "Travel", false)
        try replace(model, on: Self.mine.lua)
        save(model)
        #expect(try chords(model, "Home") == ["alt+s"])
        #expect(try chords(model, "Travel") == ["alt+s"])
    }

    /// The files compare a chord as text.
    @Test("Replace takes the chord as its holder spells it")
    func holderSpelling() throws {
        let model = try makeModel(work: [Self.mine])
        try replace(model, on: Self.mine.lua, as: "option+s")
        let taker = try id(model, Self.mine.lua).uuidString
        model.setProfile(.key, taker, "Home", true)
        save(model)
        #expect(try chords(model, "Home", Self.mine.lua) == ["alt+s"])
        #expect(try chords(model, "Home").isEmpty)
        #expect(try chords(model, "Travel") == ["alt+s"])
    }

    // MARK: - Clear

    @Test("× asks while others share the row, and here is here")
    func clearHere() throws {
        let model = try makeModel()
        let row = try #require(model.config.layers[0].bindings.first)
        #expect(
            model.keyRemovalReach(row)?.users == ["Work", "Home", "Travel"]
        )
        try clear(model, .here)
        save(model)
        #expect(try chords(model, "Work") == [""])
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    @Test("a row cleared here and trashed then stays in the others")
    func clearHereThenTrash() throws {
        let model = try makeModel()
        try clear(model, .here)
        try trash(model)
        save(model)
        #expect(try chords(model, "Work").isEmpty)
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    @Test("a key cleared everywhere stays so when an own row takes it")
    func clearEverywhere() throws {
        let model = try makeModel(work: [Self.mine])
        try clear(model, .everywhere)
        try write(model, id(model, Self.mine.lua), "alt+s")
        save(model)
        #expect(try chords(model, "Home") == [""])
    }

    @Test("a row cleared here and given its key again is as it was")
    func clearThenBack() throws {
        let model = try makeModel()
        try clear(model, .here)
        try write(model, id(model), "alt+s")
        let row = try #require(model.config.layers[0].bindings.first)
        model.noteRecordedCombo(row, in: model.config.layers[0].bindings)
        #expect(!model.isDirty)
        #expect(model.keyReach(row.id)?.shared == true)
        // Its next key is everyone's again.
        try write(model, row.id, "alt+f")
        save(model)
        #expect(try chords(model, "Home") == ["alt+f"])
    }

    /// Replace takes a Built-in row away; its key back is a new row.
    @Test("a removed row recorded again as it was is shared again")
    func removedThenBack() throws {
        let model = try makeModel(work: [Self.mine])
        try model.releaseKey(id(model))
        model.config.layers[0].bindings.removeAll {
            $0.lua == Self.safari.lua
        }
        let back = KeyBinding(combo: "alt+s", lua: Self.safari.lua)
        model.config.layers[0].bindings.append(back)
        model.noteRecordedCombo(back, in: model.config.layers[0].bindings)
        #expect(model.reachEdits.releasedKeys.isEmpty)
        try write(model, back.id, "alt+j")
        save(model)
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    @Test("a released row ticked back to everyone asks again")
    func tickedBackAsks() throws {
        let model = try makeModel(work: [Self.mine])
        try replace(model, on: Self.mine.lua)
        try write(model, id(model), "alt+f")
        try model.setAllProfiles(.key, id(model).uuidString, true)
        let row = try #require(
            model.config.layers[0].bindings.first { $0.combo == "alt+f" }
        )
        #expect(model.keyRemovalReach(row)?.users.count == 3)
        try clear(model, .here)
        save(model)
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    /// The rule half landed, the page's own shortcuts did not.
    @Test("a half-landed Save keeps what the retry must know")
    func halfLandedSave() throws {
        let model = try makeModel(work: [Self.mine])
        try replace(model, on: Self.mine.lua)
        model.adoptRuleHalf()
        save(model)
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    @Test("everywhere keeps to the profiles a tick names")
    func clearEverywhereOfAList() throws {
        let model = try makeModel()
        let row = try id(model).uuidString
        model.setAllProfiles(.key, row, false)
        model.setProfile(.key, row, "Travel", false)
        try clear(model, .everywhere)
        save(model)
        #expect(try chords(model, "Home") == [""])
        #expect(try chords(model, "Travel") == ["alt+s"])
    }

    // MARK: - A shared key the page does not draw

    /// Work leaves ⌥S out and puts a new shared row on it.
    private func hidden() throws -> (SettingsModel, UUID) {
        let model = try makeModel(workLeavesOut: ["alt+s"])
        let row = KeyBinding(combo: "alt+s", lua: Self.new)
        model.config.layers[0].bindings.append(row)
        return (model, row.id)
    }

    @Test("a new shared row names the hidden one it takes the key from")
    func namesTheHiddenOne() throws {
        let (model, row) = try hidden()
        let reading = try #require(model.keyReach(row))
        #expect(
            reading.evicted == ["Home": "print(1)", "Travel": "print(1)"]
        )
        #expect(
            RuleReachWords.spoken(reading)
                == "All profiles; ⚠ Key is used for print(1)"
        )
        save(model)
        #expect(try chords(model, "Home").isEmpty)
    }

    @Test("the row kept to this profile takes nothing and says nothing")
    func untickedSaysNothing() throws {
        let (model, row) = try hidden()
        model.setAllProfiles(.key, row.uuidString, false)
        for name in ["Home", "Travel"] {
            model.setProfile(.key, row.uuidString, name, false)
        }
        let reading = try #require(model.keyReach(row))
        #expect(reading.evicted.isEmpty)
        #expect(RuleReachWords.warnings(reading).isEmpty)
        save(model)
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    @Test("a key this page drew needs no second warning")
    func drawnSaysNothing() throws {
        let model = try makeModel()
        model.config.layers[0].bindings = [
            KeyBinding(combo: "alt+s", lua: Self.new)
        ]
        let reading = try #require(model.keyReach(id(model, Self.new)))
        #expect(reading.shared)
        #expect(reading.evicted.isEmpty)
    }
}
