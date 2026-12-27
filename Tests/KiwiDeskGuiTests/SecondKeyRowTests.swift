import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Edits that took one of an action's keys for another because it was
/// told by its action, its chord or its place (#4312). Every test
/// reads the files after a Save.
@Suite("a shortcut is told by its row (#4312)", .serialized)
@MainActor
struct SecondKeyRowTests {
    private static let lua = "print(1)"
    private static let other = "print(2)"
    private static let j = KeyBinding(combo: "alt+j", lua: lua)
    private static let l = KeyBinding(combo: "alt+l", lua: lua)

    private func layer(_ rows: [KeyBinding]) -> KeyLayer {
        KeyLayer(name: KeyLayer.defaultName, bindings: rows)
    }

    private func makeModel(
        _ shared: [KeyBinding],
        work: [KeyBinding] = [],
        home: [KeyBinding] = [],
        homeLeavesOut: [String] = []
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = [layer(shared)]
        try core.guiConfigStore.save(config)
        for (name, rows, removed) in [
            ("Work", work, []), ("Home", home, homeLeavesOut),
        ] {
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1"), SpaceID("2")],
                spaceModes: [:],
                settings: TilingSettings()
            )
            let over = KeyLayerOverride(
                layers: rows.isEmpty ? [] : [layer(rows)],
                removed: [KeyLayer.defaultName: removed]
            )
            profile.layers = over.isEmpty ? nil : over
            if name == "Work" {
                try core.profiles.save(profile)
            } else {
                try core.profiles.write(profile)
            }
        }
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    /// What `name` runs from its file, the shared rows for nil.
    private func runs(_ model: SettingsModel, _ name: String? = nil) throws
        -> Set<String>
    {
        let shared = model.core.guiConfigStore.load()?.layers ?? []
        let own = try name.map {
            try model.core.profiles.read(name: $0).layers
        }
        let layers = own??.resolved(onto: shared) ?? shared
        return Set(
            layers.flatMap(\.bindings).map { "\($0.combo) \($0.lua)" }
        )
    }

    private func save(_ model: SettingsModel) throws {
        let page = Set(
            model.config.layers.flatMap(\.bindings).map {
                "\($0.combo) \($0.lua)"
            }
        )
        let name = try #require(model.reachProfile)
        if model.editingProfile == nil {
            model.updateActiveProfile()
        } else {
            model.saveEditedProfile()
        }
        #expect(model.profileWarning == nil)
        #expect(!model.isDirty)
        #expect(model.reachEdits.isEmpty)
        #expect(try runs(model, name) == page)
    }

    private func at(_ model: SettingsModel, _ combo: String) throws -> Int {
        try #require(
            model.config.layers[0].bindings.firstIndex { $0.combo == combo }
        )
    }

    // MARK: Rows told apart

    @Test("a key added on a stored page is that profile's alone")
    func addedOnAStoredPage() throws {
        let model = try makeModel([Self.j], homeLeavesOut: ["alt+j"])
        model.selectEditTarget("Home")
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "alt+k", lua: Self.lua)
        )
        try save(model)
        #expect(try runs(model) == ["alt+j print(1)"])
        #expect(try runs(model, "Work") == ["alt+j print(1)"])
        #expect(try runs(model, "Home") == ["alt+k print(1)"])
    }

    @Test("a chord taken by another action leaves an old mark behind")
    func staleMark() throws {
        let model = try makeModel([Self.j], homeLeavesOut: ["alt+j"])
        model.config.layers[0].bindings = [
            KeyBinding(combo: "alt+j", lua: Self.other)
        ]
        try save(model)
        #expect(try runs(model) == ["alt+j print(2)"])
        #expect(try runs(model, "Home") == ["alt+j print(2)"])
    }

    @Test("both shared keys go while the profile's own one moves")
    func sharedGoOwnMoves() throws {
        let own = KeyBinding(combo: "alt+m", lua: Self.lua)
        let model = try makeModel([Self.j, Self.l], work: [own])
        for combo in ["alt+j", "alt+l"] {
            let row = model.config.layers[0].bindings[try at(model, combo)]
            model.recordKeyRemoval(row, .everywhere)
            model.config.layers[0].bindings.removeAll { $0.id == row.id }
        }
        model.config.layers[0].bindings[try at(model, "alt+m")].combo = "alt+n"
        try save(model)
        #expect(try runs(model).isEmpty)
        #expect(try runs(model, "Work") == ["alt+n print(1)"])
        #expect(try runs(model, "Home").isEmpty)
    }

    // MARK: A pick stays on its row

    /// A key of Work's own in a layer, ticked for Home.
    private func ticked() throws -> (model: SettingsModel, id: String) {
        let model = try makeModel([Self.j])
        let row = KeyBinding(combo: "alt+k", lua: Self.other)
        model.config.layers[0].bindings.append(row)
        let id = row.id.uuidString
        model.setAllProfiles(.key, id, false)
        model.setProfile(.key, id, "Home", true)
        #expect(
            model.reachEdits.keyPicks[row.id] == .listed(["Work", "Home"])
        )
        return (model, id)
    }

    @Test("through a new chord and a new action")
    func editedRow() throws {
        let (model, id) = try ticked()
        let place = try at(model, "alt+k")
        model.config.layers[0].bindings[place].combo = "alt+n"
        model.config.layers[0].bindings[place].lua = "print(3)"
        #expect(UUID(uuidString: id).flatMap(model.keyReach)?.shared == false)
        try save(model)
        #expect(try runs(model) == ["alt+j print(1)"])
        for name in ["Work", "Home"] {
            #expect(
                try runs(model, name) == ["alt+j print(1)", "alt+n print(3)"]
            )
        }
    }

    @Test("dropped with the row")
    func droppedWithTheRow() throws {
        let (model, id) = try ticked()
        let row = model.config.layers[0].bindings[try at(model, "alt+k")]
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        #expect(model.reachEdits.reach[.key]?[id] == nil)
        // A row the draft added leaves nothing to remove.
        #expect(model.reachEdits.isEmpty)
        #expect(!model.isDirty)
    }

    @Test("dropped with the row's revert, which brings it back unpicked")
    func droppedWithTheRevert() throws {
        let model = try makeModel([Self.j])
        let id = model.config.layers[0].bindings[0].id.uuidString
        model.setAllProfiles(.key, id, false)
        model.config.layers[0].bindings[0].combo = "alt+k"
        #expect(model.reachEdits.reach[.key]?[id] != nil)
        model.revertBinding(layer: KeyLayer.defaultName, lua: Self.lua)
        #expect(model.config.layers[0].bindings.map(\.combo) == ["alt+j"])
        #expect(model.reachEdits.isEmpty)
        #expect(!model.isDirty)
    }

    /// Both rows would otherwise be on the page under one id.
    @Test("a revert of a key given another action leaves one row of it")
    func revertAfterANewAction() throws {
        let model = try makeModel([Self.j])
        model.config.layers[0].bindings[0].combo = "alt+k"
        model.config.layers[0].bindings[0].lua = Self.other
        model.revertBinding(layer: KeyLayer.defaultName, lua: Self.lua)
        #expect(model.config.layers[0].bindings.map(\.combo) == ["alt+j"])
        #expect(!model.isDirty)
    }

    // MARK: Many edits, Save after Save

    struct Generator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963
            return state ^ (state >> 29)
        }
    }

    /// `KeyReachModelTests` holds who gets what; this holds that the
    /// page's own ids reach it: each Save leaves the files the page
    /// showed, and a clean draft.
    @Test(
        "a page is saved as it shows, however it was edited",
        arguments: 0..<12
    )
    func chains(_ seed: Int) throws {
        var random = Generator(state: UInt64(seed) &* 977 &+ 5)
        let own = KeyBinding(combo: "alt+h", lua: Self.lua)
        let model = try makeModel(
            [Self.j, Self.l, KeyBinding(combo: "alt+k", lua: Self.other)],
            work: seed.isMultiple(of: 2) ? [own] : [],
            home: seed.isMultiple(of: 3) ? [own] : [],
            homeLeavesOut: seed.isMultiple(of: 4) ? ["alt+l"] : []
        )
        var saves = 0
        for _ in 0..<5 {
            let page = Bool.random(using: &random) ? "Home" : nil
            if let page { model.selectEditTarget(page) }
            for _ in 0..<Int.random(in: 1...3, using: &random) {
                try edit(model, &random)
            }
            if model.isDirty {
                try save(model)
                saves += 1
            }
            if page != nil { model.selectEditTarget(nil) }
        }
        // Edits can cancel out, never most of the time.
        #expect(saves >= 2)
    }

    private func edit(_ model: SettingsModel, _ random: inout Generator) throws
    {
        let rows = model.config.layers[0].bindings
        let chords = ["alt+j", "alt+k", "alt+l", "alt+h", "alt+n", "alt+p"]
        let free = chords.filter { chord in
            !rows.contains { $0.combo == chord }
        }
        let row = rows.randomElement(using: &random)
        let place = rows.firstIndex { $0.id == row?.id }
        switch Int.random(in: 0..<6, using: &random) {
        case 0:
            guard let row else { return }
            let removal: RuleRemoval =
                Bool.random(using: &random) ? .here : .everywhere
            model.recordKeyRemoval(row, removal)
            model.config.layers[0].bindings.removeAll { $0.id == row.id }
        case 1:
            guard let combo = free.randomElement(using: &random) else {
                return
            }
            model.config.layers[0].bindings.append(
                KeyBinding(
                    combo: combo,
                    lua: Bool.random(using: &random) ? Self.lua : Self.other
                )
            )
        case 2:
            guard let place else { return }
            model.config.layers[0].bindings[place].lua = "print(3)"
        case 3:
            guard let row else { return }
            model.revertBinding(layer: KeyLayer.defaultName, lua: row.lua)
        default:
            guard let place, let combo = free.randomElement(using: &random)
            else { return }
            model.config.layers[0].bindings[place].combo = combo
        }
    }
}
