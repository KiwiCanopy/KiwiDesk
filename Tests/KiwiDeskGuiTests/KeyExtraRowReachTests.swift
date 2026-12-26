import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// "Applies to" and the trash on an action's further key (#4302),
/// which is the edited profile's own: shared ⌥J, Work's own ⌥H.
@Suite("a further key's reach on its page (#4302)", .serialized)
@MainActor
struct KeyExtraRowReachTests {
    private static let row = KeyBinding(combo: "alt+h", lua: "print(1)")

    private func profile(
        _ name: String,
        _ layers: KeyLayerOverride? = nil
    ) -> Profile {
        var profile = Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings()
        )
        profile.layers = layers
        return profile
    }

    private func layer(_ rows: [KeyBinding]) -> KeyLayer {
        KeyLayer(name: KeyLayer.defaultName, bindings: rows)
    }

    /// Work is loaded, Home stored; `shared` is gui.json's layer.
    private func makeModel(
        _ shared: [KeyBinding],
        work: [KeyBinding]? = nil,
        home: [KeyBinding]? = nil
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = [layer(shared)]
        try core.guiConfigStore.save(config)
        func over(_ rows: [KeyBinding]?) -> KeyLayerOverride? {
            rows.map { KeyLayerOverride(layers: [layer($0)]) }
        }
        try core.profiles.save(profile("Work", over(work)))
        try core.profiles.write(profile("Home", over(home)))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func base(_ model: SettingsModel) -> [KeyLayer] {
        model.core.guiConfigStore.load()?.layers ?? []
    }

    private func file(
        _ model: SettingsModel,
        _ name: String
    ) throws -> KeyLayerOverride? {
        try model.core.profiles.read(name: name).layers
    }

    /// The chords `name` runs `lua` on, as its file resolves them.
    private func chords(
        _ model: SettingsModel,
        _ name: String,
        _ lua: String = row.lua
    ) throws -> [String] {
        let shared = base(model)
        let layers = try file(model, name)?.resolved(onto: shared) ?? shared
        return layers.flatMap(\.bindings).filter { $0.lua == lua }
            .map(\.combo)
    }

    private func save(_ model: SettingsModel) {
        model.updateActiveProfile()
        #expect(model.profileWarning == nil)
    }

    private static let shared = KeyBinding(combo: "alt+j", lua: row.lua)

    private func shared(_ model: SettingsModel) -> [String] {
        base(model).flatMap(\.bindings).filter { $0.lua == Self.row.lua }
            .map(\.combo)
    }

    private let key = RuleReachTable<String>.keyID(
        layer: KeyLayer.defaultName,
        lua: row.lua
    )

    private func opened() throws -> SettingsModel {
        try makeModel([Self.shared], work: [Self.row])
    }

    /// The trash of the row on `combo`, as its button runs it.
    private func trash(
        _ model: SettingsModel,
        _ combo: String,
        _ removal: RuleRemoval = .everywhere
    ) throws {
        let rows = model.config.layers[0].bindings
        let row = try #require(rows.first { $0.combo == combo })
        model.recordKeyRemoval(row, layer: KeyLayer.defaultName, removal)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
    }

    @Test("the further key reads as this profile's, its boxes greyed")
    func reading() throws {
        let model = try opened()
        let extra = try #require(model.keyReach(key, value: "alt+h"))
        #expect(extra.extraKey)
        #expect(RuleReachWords.label(extra) == "Work only")
        #expect(!extra.allTickable)
        #expect(RuleReachWords.differing(extra) == nil)
        #expect(RuleReachWords.notes(extra).isEmpty)
        #expect(
            RuleReachWords.allCaption(extra).hasPrefix(
                "This action has another key."
            )
        )
        let shared = try #require(model.keyReach(key, value: "alt+j"))
        #expect(shared.shared)
        #expect(shared.users == ["Work", "Home"])
        #expect(shared.allTickable)
    }

    @Test("each row's column takes its own reading")
    func columnReadsItsRow() throws {
        let model = try opened()
        let columns = model.config.layers[0].bindings.map {
            KeyReachColumn(
                model: model,
                layer: KeyLayer.defaultName,
                binding: $0
            )
        }
        #expect(columns.map { $0.reading?.extraKey } == [false, true])
    }

    @Test("a tick on the further key is refused")
    func ticksAreRefused() throws {
        let model = try opened()
        model.setAllProfiles(.key, key, true, keyValue: "alt+h")
        model.setProfile(.key, key, "Home", true, keyValue: "alt+h")
        #expect(model.reachEdits.isEmpty)
    }

    @Test("its trash takes that key from this profile alone")
    func trashTakesTheFurtherKey() throws {
        let model = try opened()
        try trash(model, "alt+h")
        #expect(model.reachEdits.isEmpty)
        save(model)
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    @Test("with the shared key gone the further one can be shared")
    func ticksWorkOnceItIsAlone() throws {
        let model = try opened()
        try trash(model, "alt+j")
        let alone = try #require(model.keyReach(key, value: "alt+h"))
        #expect(!alone.extraKey)
        #expect(!alone.shared)
        #expect(alone.users == ["Work"])
        model.setAllProfiles(.key, key, true, keyValue: "alt+h")
        #expect(model.keyReach(key, value: "alt+h")?.shared == true)
        save(model)
        #expect(shared(model) == ["alt+h"])
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(try chords(model, "Home") == ["alt+h"])
    }

    @Test("one more profile takes it, and the removal still counts")
    func listedAfterTheRemoval() throws {
        let model = try opened()
        try trash(model, "alt+j")
        model.setProfile(.key, key, "Home", true, keyValue: "alt+h")
        save(model)
        #expect(shared(model).isEmpty)
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(try chords(model, "Home") == ["alt+h"])
    }

    @Test("a pick made for the shared key never moves to the further one")
    func sharedPickStays() throws {
        let model = try opened()
        model.setAllProfiles(.key, key, false, keyValue: "alt+j")
        try trash(model, "alt+j")
        #expect(model.keyReach(key, value: "alt+h")?.users == ["Work"])
        save(model)
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(try chords(model, "Home").isEmpty)
    }

    @Test("a row in its own words on the shared key is no further one")
    func ownWords() throws {
        var worded = Self.shared
        worded.desc = "Mine"
        let model = try makeModel([Self.shared], work: [worded])
        #expect(model.keyReach(key, value: "alt+j")?.extraKey == false)
    }

    @Test("both keys cleared here: the shared one stays for the others")
    func bothClearedHere() throws {
        let model = try opened()
        try trash(model, "alt+j", .here)
        let left = try #require(model.config.layers[0].bindings.first)
        #expect(
            model.keyRemovalReach(left, layer: KeyLayer.defaultName) == nil
        )
        try trash(model, "alt+h")
        save(model)
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Work").isEmpty)
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    @Test("a key taken here alone stays shared beside the picked one")
    func pickAfterRemovalHere() throws {
        let model = try opened()
        try trash(model, "alt+j", .here)
        model.setProfile(.key, key, "Home", true, keyValue: "alt+h")
        save(model)
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(try chords(model, "Home") == ["alt+h"])
    }

    @Test("a profile ticked and unticked leaves All profiles on")
    func untickKeepsAllProfiles() throws {
        let model = try opened()
        try trash(model, "alt+j")
        model.setAllProfiles(.key, key, true, keyValue: "alt+h")
        model.setProfile(.key, key, "Home", true, keyValue: "alt+h")
        model.setProfile(.key, key, "Home", false, keyValue: "alt+h")
        #expect(model.keyReach(key, value: "alt+h")?.shared == true)
        save(model)
        #expect(shared(model) == ["alt+h"])
    }

    @Test("a picked key's trash", arguments: [RuleRemoval.everywhere, .here])
    func trashOfAPickedKey(_ first: RuleRemoval) throws {
        let model = try opened()
        try trash(model, "alt+j", first)
        model.setProfile(.key, key, "Home", true, keyValue: "alt+h")
        let row = try #require(model.config.layers[0].bindings.first)
        #expect(
            model.keyRemovalReach(row, layer: KeyLayer.defaultName) == nil
        )
        try trash(model, "alt+h")
        save(model)
        let left = first == .here ? ["alt+j"] : []
        #expect(shared(model) == left)
        #expect(try chords(model, "Work").isEmpty)
        #expect(try chords(model, "Home") == left)
    }

    @Test("a pick stays with its row when the shared one runs another")
    func sharedRowChangesItsAction() throws {
        let model = try opened()
        model.setAllProfiles(.key, key, false, keyValue: "alt+j")
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.combo == "alt+j"
            }
        )
        model.config.layers[0].bindings[at].lua = "print(2)"
        save(model)
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(try chords(model, "Home").isEmpty)
    }

    @Test("a key added after the pick takes no reach from it")
    func addedAfterThePick() throws {
        let model = try opened()
        try trash(model, "alt+j")
        model.setAllProfiles(.key, key, true, keyValue: "alt+h")
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "alt+k", lua: Self.row.lua)
        )
        #expect(model.keyReach(key, value: "alt+h")?.shared == true)
        #expect(model.keyReach(key, value: "alt+k")?.extraKey == true)
        save(model)
        #expect(try chords(model, "Home") == ["alt+h"])
    }

    @Test("another profile already on the same key is named")
    func usersByTheRowsOwnKey() throws {
        let model = try opened()
        var home = profile(
            "Home",
            KeyLayerOverride(layers: [layer([Self.row])])
        )
        home.layers?.removed = [KeyLayer.defaultName: ["alt+j"]]
        try model.core.profiles.write(home)
        model.reload()
        try trash(model, "alt+j")
        let row = try #require(model.keyReach(key, value: "alt+h"))
        #expect(row.users == ["Work", "Home"])
        #expect(row.own.isEmpty)
    }

    @Test("a revert takes the pick from the row it brings back")
    func revertDropsThePick() throws {
        let model = try opened()
        try trash(model, "alt+j")
        model.setProfile(.key, key, "Home", true, keyValue: "alt+h")
        model.revertBinding(layer: KeyLayer.defaultName, lua: Self.row.lua)
        #expect(model.config.layers[0].bindings.count == 2)
        try trash(model, "alt+j", .here)
        save(model)
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    @Test("a stored page gives its own key away the same way")
    func storedPage() throws {
        let model = try makeModel([Self.shared], home: [Self.row])
        model.selectEditTarget("Home")
        try trash(model, "alt+j", .here)
        model.setProfile(.key, key, "Work", true, keyValue: "alt+h")
        model.saveEditedProfile()
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+h"])
        #expect(try chords(model, "Work") == ["alt+h"])
    }

    @Test("a picked key given another action is that action's further one")
    func pickedRowChangesItsAction() throws {
        let other = KeyBinding(combo: "alt+n", lua: "print(2)")
        let model = try makeModel([Self.shared], work: [Self.row, other])
        try trash(model, "alt+j")
        model.setProfile(.key, key, "Home", true, keyValue: "alt+h")
        let rows = model.config.layers[0].bindings
        let at = try #require(rows.firstIndex { $0.combo == "alt+h" })
        model.config.layers[0].bindings[at].lua = other.lua
        save(model)
        #expect(try chords(model, "Home", other.lua).isEmpty)
        #expect(try chords(model, "Work", other.lua).count == 2)
    }
}
