import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The doors that re-read or rewrite the page under a draft: a row keeps
/// its id on both sides of the draft's diff, and an earlier edit keeps
/// the reach it was given (#4312). Every test reads the files after a
/// Save.
@Suite("a draft's shortcut rows keep their ids (#4312)", .serialized)
@MainActor
struct DraftRowIDTests {
    private static let lua = "print(1)"
    private static let j = KeyBinding(combo: "alt+j", lua: lua)
    private static let l = KeyBinding(combo: "alt+l", lua: lua)

    private func layer(_ rows: [KeyBinding]) -> KeyLayer {
        KeyLayer(name: KeyLayer.defaultName, bindings: rows)
    }

    /// Work is loaded, Home stored; each leaves out `leavingOut`'s
    /// chords.
    private func makeModel(
        _ layers: [KeyLayer],
        leavingOut: [String: [String]] = [:]
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = layers
        try core.guiConfigStore.save(config)
        for name in ["Work", "Home"] {
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1"), SpaceID("2")],
                spaceModes: [:],
                settings: TilingSettings()
            )
            if let chords = leavingOut[name] {
                profile.layers = KeyLayerOverride(
                    removed: [KeyLayer.defaultName: chords]
                )
            }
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

    /// The chords `name` runs `lua` on, by its file.
    private func chords(
        _ model: SettingsModel,
        _ name: String,
        _ lua: String = lua
    ) throws -> Set<String> {
        let shared = model.core.guiConfigStore.load()?.layers ?? []
        let own = try model.core.profiles.read(name: name).layers
        return Set(
            (own?.resolved(onto: shared) ?? shared).flatMap(\.bindings)
                .filter { $0.lua == lua }.map(\.combo)
        )
    }

    private func save(_ model: SettingsModel) {
        if model.editingProfile == nil {
            model.updateActiveProfile()
        } else {
            model.saveEditedProfile()
        }
        #expect(model.profileWarning == nil)
        #expect(!model.isDirty)
    }

    private func trash(
        _ model: SettingsModel,
        _ row: KeyBinding,
        _ removal: RuleRemoval
    ) {
        model.recordKeyRemoval(row, removal)
        for at in model.config.layers.indices {
            model.config.layers[at].bindings.removeAll { $0.id == row.id }
        }
    }

    /// Whether the draft and the page it is read against name every row
    /// they share alike.
    private func expectOneIDEach(_ model: SettingsModel) {
        let clean = model.cleanConfig.layers.flatMap(\.bindings)
        for row in model.config.layers.flatMap(\.bindings) {
            guard let same = clean.first(where: { $0 == row }) else {
                continue
            }
            #expect(same.id == row.id, "\(row.combo)")
        }
    }

    // MARK: Another Mac's change

    private func syncIn(
        _ model: SettingsModel,
        changing first: (inout KeyBinding) -> Void = { _ in }
    ) throws {
        var stored = try #require(model.core.guiConfigStore.load())
        first(&stored.layers[0].bindings[0])
        stored.floatRules.append("com.elsewhere")
        try model.core.guiConfigStore.save(stored)
        model.adoptSyncedChange(
            SyncedChange(paths: ["gui.json"], mac: "Studio")
        )
        #expect(model.isDirty)
        expectOneIDEach(model)
    }

    @Test(
        "a key trashed for this profile stays the others' through a sync",
        arguments: ["Work", "Home"]
    )
    func trashThroughASync(_ page: String) throws {
        let model = try makeModel([layer([Self.j, Self.l])])
        if page != "Work" { model.selectEditTarget(page) }
        let row = try #require(model.config.layers[0].bindings.first)
        trash(model, row, .here)
        // Also where the other Mac gave that key new words.
        try syncIn(model) { $0.desc = "Theirs" }
        save(model)
        let other = page == "Work" ? "Home" : "Work"
        #expect(try chords(model, page) == ["alt+l"])
        #expect(try chords(model, other) == ["alt+j", "alt+l"])
    }

    @Test(
        "a key moved through a sync stays left out where it was",
        arguments: ["Work", "Home"]
    )
    func moveThroughASync(_ page: String) throws {
        let other = page == "Work" ? "Home" : "Work"
        let model = try makeModel(
            [layer([Self.j, Self.l])],
            leavingOut: [other: ["alt+j"]]
        )
        if page != "Work" { model.selectEditTarget(page) }
        model.config.layers[0].bindings[0].combo = "alt+k"
        try syncIn(model)
        save(model)
        #expect(try chords(model, page) == ["alt+k", "alt+l"])
        #expect(try chords(model, other) == ["alt+l"])
    }

    // MARK: A write from outside Settings

    private func sequence(_ step: String) -> KeyBinding {
        .sequence(
            combo: "alt+s",
            label: "S",
            steps: [KeyBinding(combo: step, lua: "print(9)")]
        )
    }

    @Test("a sequence written from outside is one row on both sides")
    func sequenceFromOutside() throws {
        let model = try makeModel([layer([Self.j, sequence("h")])])
        model.config.settings.gapsGlobal.inner.horizontal += 7
        var stored = try #require(model.core.guiConfigStore.load())
        stored.layers = [layer([Self.j, sequence("k")])]
        try model.core.guiConfigStore.save(stored)
        model.adoptRuleKeep()
        let row = try #require(
            model.config.layers.flatMap(\.sequences).first
        )
        #expect(row.steps?.first?.combo == "k")
        expectOneIDEach(model)
        // So its trash for this profile is recorded, and stays here.
        #expect(model.keyRemovalReach(row) != nil)
        trash(model, row, .here)
        save(model)
        let home = try model.core.profiles.read(name: "Home").layers
        let shared = try #require(model.core.guiConfigStore.load()?.layers)
        #expect(home == nil)
        #expect(shared.flatMap(\.sequences) == [sequence("k")])
        #expect(
            try model.core.profiles.read(name: "Work").layers?.removed
                == [KeyLayer.defaultName: ["alt+s"]]
        )
    }

    @Test("a sequence moved in the draft and written outside is two rows")
    func movedSequenceFromOutside() throws {
        let model = try makeModel([layer([Self.j, sequence("h")])])
        model.config.layers[0].bindings[1].combo = "alt+t"
        var stored = try #require(model.core.guiConfigStore.load())
        stored.layers = [layer([Self.j, sequence("k")])]
        try model.core.guiConfigStore.save(stored)
        model.adoptRuleKeep()
        let rows = model.config.layers[0].bindings
        #expect(Set(rows.map(\.id)).count == rows.count)
        #expect(Set(rows.map(\.combo)) == ["alt+j", "alt+t", "alt+s"])
        expectOneIDEach(model)
    }

    @Test("a key added from outside is one row on both sides")
    func keyFromOutside() throws {
        let model = try makeModel([layer([Self.j])])
        model.config.settings.gapsGlobal.inner.horizontal += 7
        var stored = try #require(model.core.guiConfigStore.load())
        stored.layers = [layer([Self.j, Self.l])]
        try model.core.guiConfigStore.save(stored)
        model.adoptRuleKeep()
        #expect(model.config.layers[0].bindings.count == 2)
        #expect(model.cleanConfig.layers[0].bindings.count == 2)
        expectOneIDEach(model)
    }

    // MARK: Restore Defaults over an earlier edit

    @Test(
        "a restore leaves the reach an earlier trash was given",
        arguments: [RuleRemoval.here, .everywhere]
    )
    func restoreKeepsATrash(_ removal: RuleRemoval) throws {
        let nav = KeyLayer(
            name: "nav",
            bindings: [KeyBinding(combo: "h", lua: "print(7)")]
        )
        let model = try makeModel([layer([Self.j]), nav])
        let row = try #require(model.config.layers[1].bindings.first)
        trash(model, row, removal)
        model.resetShortcutsToDefaults(reach: .here)
        save(model)
        #expect(try chords(model, "Work", "print(7)").isEmpty)
        #expect(
            try chords(model, "Home", "print(7)")
                == (removal == .here ? ["h"] : [])
        )
    }

    @Test("a restore leaves a new key every profile's")
    func restoreKeepsAnAddedKey() throws {
        let model = try makeModel([layer([Self.j])])
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "ctrl+alt+shift+cmd+f19", lua: "print(3)")
        )
        model.resetShortcutsToDefaults(reach: .here)
        save(model)
        #expect(try chords(model, "Work", "print(3)").count == 1)
        #expect(try chords(model, "Home", "print(3)").count == 1)
    }

    // MARK: A stored page

    @Test("an unedited page of a profile with its own keys is no edit")
    func storedPageIsNoEdit() throws {
        let model = try makeModel(
            [layer([Self.j, Self.l])],
            leavingOut: ["Home": ["alt+j"]]
        )
        model.selectEditTarget("Home")
        #expect(model.pendingReach == nil)
        #expect(!model.isDirty)
    }

    @Test("a copy keeps out a key the draft put another in place of")
    func copyKeepsACoveredMark() throws {
        let other = KeyBinding(combo: "alt+k", lua: "print(3)")
        let model = try makeModel(
            [layer([Self.j, other])],
            leavingOut: ["Home": ["alt+j"]]
        )
        model.selectEditTarget("Home")
        model.config.layers[0].bindings[0].combo = "alt+j"
        model.saveEditedProfileCopy(named: "Copy")
        #expect(model.profileWarning == nil)
        let copy = try model.core.profiles.read(name: "Copy").layers
        #expect(
            copy?.removed[KeyLayer.defaultName]?.contains("alt+j") == true
        )
        #expect(try chords(model, "Copy", "print(3)") == ["alt+j"])
    }

    @Test("a copy leaves out what the draft does, not what the file did")
    func copyTakesTheDraftsMarks() throws {
        let model = try makeModel(
            [layer([Self.j, Self.l])],
            leavingOut: ["Home": ["alt+j"]]
        )
        model.selectEditTarget("Home")
        let row = try #require(model.config.layers[0].bindings.first)
        trash(model, row, .here)
        model.config.layers[0].bindings = [
            Self.j, KeyBinding(combo: "alt+l", lua: "print(3)"),
        ]
        model.saveEditedProfileCopy(named: "Copy")
        #expect(model.profileWarning == nil)
        let copy = try model.core.profiles.read(name: "Copy").layers
        #expect(copy?.removed == [KeyLayer.defaultName: ["alt+l"]])
        #expect(copy?.layers.flatMap(\.bindings).map(\.combo) == ["alt+l"])
    }

    // MARK: No profile loaded

    @Test("with no profile loaded, a moved key stays left out")
    func pagelessMove() throws {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [layer([Self.j, Self.l])]
        try core.guiConfigStore.save(config)
        var home = Profile(
            name: "Home",
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings()
        )
        home.layers = KeyLayerOverride(
            removed: [KeyLayer.defaultName: ["alt+j"]]
        )
        try core.profiles.write(home)
        let model = makeTestModel(core: core)
        model.reload()
        #expect(model.reachProfile == nil)
        #expect(model.pendingReach == nil)
        model.config.layers[0].bindings[0].combo = "alt+m"
        model.saveGlobals(mergingLiveSpaces: false)
        #expect(model.profileWarning == nil)
        #expect(try chords(model, "Home") == ["alt+l"])
        #expect(
            model.core.guiConfigStore.load()?.layers[0].bindings.map(\.combo)
                == ["alt+m", "alt+l"]
        )
    }
}
