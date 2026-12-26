import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A profile's row that only repeats the shared one is no value of its
/// own (#4299): it follows the shared row, and its file is written
/// when that row moves under it, not before. Every test reads the
/// files before and after a Save.
@Suite("a copied shared shortcut follows the shared one (#4299)", .serialized)
@MainActor
struct KeyOverrideCopyTests {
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

    @Test("a layer shared from one profile leaves no copy behind")
    func sharedLayerLeavesNoCopy() throws {
        let model = try makeModel([])
        #expect(model.addLayer("edit"))
        func at() throws -> Int {
            try #require(
                model.config.layers.firstIndex { $0.name == "edit" }
            )
        }
        model.config.layers[try at()].bindings = [Self.row]
        model.setLayerAllProfiles("edit", false)
        model.setLayerProfile("edit", "Home", false)
        save(model)
        #expect(try chords(model, "Home").isEmpty)
        #expect(try chords(model, "Work") == ["alt+h"])

        model.setLayerAllProfiles("edit", true)
        save(model)
        #expect(try file(model, "Work") == nil)
        #expect(try chords(model, "Home") == ["alt+h"])

        model.config.layers[try at()].bindings[0].combo = "alt+j"
        save(model)
        #expect(try chords(model, "Work") == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    @Test(
        "a copy already on disk follows an edit, from either page",
        arguments: [true, false]
    )
    func storedCopyFollows(onWork: Bool) throws {
        let model = try makeModel(
            [Self.row],
            work: onWork ? [Self.row] : nil,
            home: onWork ? nil : [Self.row]
        )
        #expect(!model.isDirty)
        #expect(model.pendingReach == nil)
        model.config.layers[0].bindings[0].combo = "alt+j"
        save(model)
        #expect(base(model).flatMap(\.bindings).map(\.combo) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+j"])
        #expect(try file(model, "Work") == nil)
        #expect(try file(model, "Home") == nil)
    }

    @Test("an unrelated Save leaves a copy's file alone")
    func unrelatedSaveLeavesTheFile() throws {
        let other = KeyBinding(combo: "alt+x", lua: "print(2)")
        let model = try makeModel([Self.row, other], home: [Self.row])
        let before = try file(model, "Home")
        model.config.settings.gapsGlobal.inner.horizontal += 7
        save(model)
        #expect(try file(model, "Home") == before)
        // A shared row the copy does not sit under moves nothing either.
        model.config.layers[0].bindings[1].combo = "alt+y"
        #expect(model.pendingReach?.writesProfile("Home") == false)
        save(model)
        #expect(try file(model, "Home") == before)
        #expect(try chords(model, "Home") == ["alt+h"])
    }

    @Test("a shared row removed, or its chord taken, takes the copy with it")
    func removalAndTakeover() throws {
        let removed = try makeModel([Self.row], home: [Self.row])
        removed.config.layers[0].bindings = []
        save(removed)
        #expect(try chords(removed, "Home").isEmpty)

        let other = KeyBinding(combo: "alt+x", lua: "print(2)")
        let taken = try makeModel([Self.row, other], home: [Self.row])
        taken.config.layers[0].bindings = [
            KeyBinding(combo: "alt+h", lua: other.lua)
        ]
        save(taken)
        #expect(try chords(taken, "Home").isEmpty)
        #expect(try chords(taken, "Home", other.lua) == ["alt+h"])
    }

    @Test("a sequence copy follows, filed alike or as typed")
    func sequenceCopyFollows() throws {
        let typed = KeyBinding(
            combo: "control+option+b",
            kind: .sequence,
            label: "Desk",
            steps: [
                KeyBinding(
                    combo: "v",
                    lua: "KiwiDesk.focus_space(\"2\")"
                )
            ]
        )
        var filed = typed
        filed.steps?[0].kind = .navigation
        filed.steps?[0].label = "Filed"
        for copy in [typed, filed] {
            let model = try makeModel([filed], work: [copy], home: [copy])
            #expect(!model.isDirty)
            let edit = "KiwiDesk.focus_space(\"1\")"
            model.config.layers[0].bindings[0].steps?[0].lua = edit
            save(model)
            for name in ["Work", "Home"] {
                #expect(try file(model, name) == nil)
            }
            #expect(
                base(model).flatMap(\.sequences).first?.steps?.first?.lua
                    == edit
            )
        }
        // A label is all that tells two typed steps apart here.
        let model = try makeModel([typed], home: [typed])
        model.config.layers[0].bindings[0].steps?[0].label = "New"
        save(model)
        #expect(try file(model, "Home") == nil)
    }

    @Test("a row in the profile's own words keeps them on the new chord")
    func ownWordsFollow() throws {
        var worded = Self.row
        worded.desc = "Mine"
        let model = try makeModel([Self.row], home: [worded])
        #expect(!model.isDirty)
        model.config.layers[0].bindings[0].combo = "alt+j"
        save(model)
        #expect(try chords(model, "Home") == ["alt+j"])
        let own = try file(model, "Home")?.layers.first?.bindings
        #expect(own?.map(\.desc) == ["Mine"])
        #expect(base(model).flatMap(\.bindings).map(\.desc) == [""])
    }

    @Test("another action taking the chord ends a row in own words")
    func ownWordsGiveUpATakenChord() throws {
        var worded = Self.row
        worded.desc = "Mine"
        let other = KeyBinding(combo: "alt+x", lua: "print(2)")
        let model = try makeModel([Self.row, other], home: [worded])
        model.config.layers[0].bindings = [
            KeyBinding(combo: "alt+h", lua: other.lua)
        ]
        save(model)
        #expect(try chords(model, "Home").isEmpty)
        #expect(try chords(model, "Home", other.lua) == ["alt+h"])
    }

    /// Two keys for one action look the same on disk whether left over
    /// or meant, so both stay.
    @Test("a second key already on disk stays, and stays put")
    func divergedKeyStays() throws {
        let shared = KeyBinding(combo: "alt+j", lua: Self.row.lua)
        let model = try makeModel([shared], home: [Self.row])
        let before = try file(model, "Home")
        #expect(!model.isDirty)
        model.config.settings.gapsGlobal.inner.horizontal += 7
        save(model)
        #expect(try file(model, "Home") == before)
        #expect(try chords(model, "Home") == ["alt+j", "alt+h"])
    }

    @Test("a second key stays when the shared key moves or goes")
    func secondKeyOutlivesTheSharedOne() throws {
        let shared = KeyBinding(combo: "alt+j", lua: Self.row.lua)
        var worded = shared
        worded.desc = "Mine"
        for home in [[Self.row], [worded, Self.row], [Self.row, worded]] {
            let model = try makeModel([shared], home: home)
            model.config.layers[0].bindings[0].combo = "alt+l"
            save(model)
            #expect(
                try chords(model, "Home").sorted() == ["alt+h", "alt+l"]
            )
            model.config.layers[0].bindings = []
            save(model)
            #expect(try chords(model, "Home") == ["alt+h"])
        }
    }

    @Test("a shared second chord lands where an own row gave it up")
    func sharedSecondChordLands() throws {
        let first = KeyBinding(combo: "alt+j", lua: Self.row.lua)
        let mine = KeyBinding(combo: "alt+h", lua: "print(2)")
        var worded = mine
        worded.desc = "Mine"
        let model = try makeModel([first, mine], home: [worded])
        model.config.layers[0].bindings = [first, Self.row]
        save(model)
        #expect(try chords(model, "Home", mine.lua).isEmpty)
        #expect(try chords(model, "Home") == ["alt+j", "alt+h"])
    }

    @Test("a copy moves with the shortcut base")
    func copyFollowsTheBaseSwitch() throws {
        let seed = try #require(
            DefaultKeybindings.bindings(
                spaces: [SpaceID("1")],
                resizeStep: 50,
                base: .standard
            ).first
        )
        let model = try makeModel([seed], home: [seed])
        model.setShortcutBase(.hyper)
        save(model)
        let moved = ShortcutBase.hyper.rebased(seed).combo
        #expect(moved != seed.combo)
        #expect(try chords(model, "Home", seed.lua) == [moved])
    }

    @Test("with no profile loaded, an edit still clears the copy")
    func pagelessEdit() throws {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = [layer([Self.row])]
        try core.guiConfigStore.save(config)
        try core.profiles.write(
            profile("Home", KeyLayerOverride(layers: [layer([Self.row])]))
        )
        let model = makeTestModel(core: core)
        model.reload()
        #expect(model.reachProfile == nil)
        #expect(model.pendingReach == nil)
        model.config.layers[0].bindings[0].combo = "alt+j"
        model.saveGlobals(mergingLiveSpaces: false)
        #expect(model.profileWarning == nil)
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    @Test("what counts as a copy")
    func copies() {
        let base = [
            KeyLayer(name: "default", icon: "star", bindings: [Self.row])
        ]
        func kept(
            _ layer: KeyLayer,
            removed: [String: [String]] = [:]
        ) -> KeyLayerOverride? {
            KeyLayerOverride(layers: [layer], removed: removed)
                .withoutCopies(of: base)
        }
        #expect(
            kept(KeyLayer(name: "default", icon: "star", bindings: [Self.row]))
                == nil
        )
        // Each keeps whole: a mark on the chord, a rival on the chord,
        // another icon, a layer the base lacks.
        let marked = kept(layer([Self.row]), removed: ["default": ["alt+h"]])
        #expect(marked?.layers == [layer([Self.row])])
        let rival = KeyBinding(combo: "alt+h", lua: "print(2)")
        let pair = layer([rival, Self.row])
        #expect(kept(pair)?.layers == [pair])
        let icon = KeyLayer(name: "default", icon: "moon", bindings: [])
        #expect(kept(icon)?.layers == [icon])
        let own = KeyLayer(name: "edit", bindings: [Self.row])
        #expect(kept(own)?.layers == [own])
    }
}
