import Foundation
import Testing

@testable import KiwiDeskCore

/// `shortcut.restore_defaults` and `gesture.restore_defaults` (#4363).
@Suite("Restore Defaults commands", .serialized)
@MainActor
struct RestoreDefaultsCommandsTests {
    private let mine = "KiwiDesk.reload_config()"

    /// The files hold the seed; Work moved its first row and has a row
    /// of its own on that row's seeded chord and one on a free chord,
    /// and Home moved the second row.
    private func desk() throws -> (
        core: KiwiCore, first: KeyBinding, second: KeyBinding
    ) {
        let core = try LayerCommandsTests.core()
        #expect(restore(core, "every_profile").isSuccess)
        let seed = try rows(core, "Work")
        let first = try #require(seed.first)
        let second = try #require(seed.dropFirst().first)
        func override(_ rows: [KeyBinding], removing chord: String)
            -> KeyLayerOverride
        {
            KeyLayerOverride(
                layers: [
                    KeyLayer(name: KeyLayer.defaultName, bindings: rows)
                ],
                removed: [KeyLayer.defaultName: [chord]]
            )
        }
        func moved(_ row: KeyBinding, to chord: String) -> KeyBinding {
            var row = row
            row.combo = chord
            return row
        }
        var work = try core.profiles.read(name: "Work")
        work.layers = override(
            [
                moved(first, to: "control+option+shift+f12"),
                KeyBinding(combo: first.combo, lua: mine),
                KeyBinding(combo: "control+option+shift+f9", lua: "own()"),
            ],
            removing: first.combo
        )
        try core.profiles.write(work)
        var home = try core.profiles.read(name: "Home")
        home.layers = override(
            [moved(second, to: "control+option+shift+f11")],
            removing: second.combo
        )
        try core.profiles.write(home)
        return (core, first, second)
    }

    private func rows(_ core: KiwiCore, _ profile: String) throws
        -> [KeyBinding]
    {
        try #require(
            try LayerCommandsTests.layers(core, profile).first {
                $0.isDefault
            }
        ).bindings
    }

    private func chords(
        _ core: KiwiCore,
        _ profile: String,
        of row: KeyBinding
    ) throws -> [String] {
        try rows(core, profile).filter { $0.lua == row.lua }.map(\.combo)
    }

    private func restore(_ core: KiwiCore, _ args: String...)
        -> CommandResponse
    {
        core.execute(
            "shortcut.restore_defaults",
            args: args.map(JSONValue.string)
        )
    }

    @Test("left out, the reach is the live profile alone")
    func shortcutsHere() throws {
        let (core, first, second) = try desk()
        let answer = restore(core)
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(try chords(core, "Work", of: first) == [first.combo])
        #expect(
            try chords(core, "Home", of: second)
                == ["control+option+shift+f11"]
        )
        let kept = try rows(core, "Work").map(\.lua)
        #expect(kept.contains("own()"))
        #expect(!kept.contains(mine))
        let data = try #require(answer.data?.objectValue)
        #expect(data["reach"] == .string("profile"))
        #expect(data["restored"] == .number(1))
        #expect(
            data["removed"]?.arrayValue?.compactMap {
                $0.objectValue?["lua"]?.stringValue
            } == [mine]
        )
        #expect(data["changed_elsewhere"] == .array([.string("Home")]))
        #expect(data["rule_profiles"] == .array([.string("Work")]))
    }

    @Test("every_profile restores the others too")
    func shortcutsEverywhere() throws {
        let (core, first, second) = try desk()
        let answer = restore(core, "every_profile")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        for profile in ["Work", "Home"] {
            #expect(try chords(core, profile, of: first) == [first.combo])
            #expect(try chords(core, profile, of: second) == [second.combo])
        }
        #expect(!restore(core, "all").isSuccess)
    }

    @Test("unsaved edits and a Lua config refuse, writing nothing")
    func shortcutsRefuse() throws {
        let (core, first, _) = try desk()
        core.settingsLink.isDraftDirty = { true }
        #expect(restore(core).error == KiwiCore.unsavedDraft)
        #expect(
            try chords(core, "Work", of: first)
                == ["control+option+shift+f12"]
        )
        #expect(!restore(try KeepFixture.core(gui: false)).isSuccess)
    }

    @Test("a row for a gone Space, layer or lineup is an orphan")
    func orphans() {
        let switches = KeyLayerEdits.switchLua("Resize")
        let lineup = LineupLuaArg.focus("Desk")
        let space = "KiwiDesk.focus_space(\"9\")"
        let rows = [switches, lineup, space, mine].map {
            KeyBinding(combo: "", lua: $0, kind: .navigation)
        }
        #expect(
            ShortcutRestore.orphans(
                in: rows,
                spaces: ["1"],
                layers: [],
                lineups: []
            ) == [switches, lineup, space]
        )
        #expect(
            ShortcutRestore.orphans(
                in: rows,
                spaces: ["9"],
                layers: ["Resize"],
                lineups: ["Desk"]
            ).isEmpty
        )
        // The user's own Lua stays; `shortcut.set` stores a lineup's
        // call as such, and Settings knows it by its shape.
        #expect(
            ShortcutRestore.orphans(
                in: [space, switches, lineup].map {
                    KeyBinding(combo: "", lua: $0, kind: .custom)
                },
                spaces: ["1"],
                layers: [],
                lineups: []
            ) == [lineup]
        )
    }

    // MARK: - Gestures

    private func gestures(_ core: KiwiCore, _ args: String...)
        -> CommandResponse
    {
        core.execute(
            "gesture.restore_defaults",
            args: args.map(JSONValue.string)
        )
    }

    /// A seeded trackpad key, and one of the mouse's.
    private func keys(_ core: KiwiCore) throws -> (GestureKey, GestureKey) {
        let seeds = GestureSeeds.seeds(on: core.mouse.gestures.shortcutBase)
            .keys.sorted { "\($0)" < "\($1)" }
        return (
            try #require(seeds.first { $0.input.device == .trackpad }),
            try #require(seeds.first { $0.input.device == .mouse })
        )
    }

    private func set(
        _ core: KiwiCore,
        base: [GestureKey: GestureEntry] = [:],
        own: [GestureKey: GestureEntry] = [:]
    ) {
        core.applyGestures(
            base: LayerGestures(defaultLayer: GestureMap(base)),
            profile: LayerGestures(defaultLayer: GestureMap(own)),
            scrollProfile: nil
        )
    }

    @Test("a device's seeds come back for the live profile")
    func gesturesHere() throws {
        let core = try KeepFixture.core()
        let (pad, mouse) = try keys(core)
        let added = GestureKey(.tap5, [.shift])
        set(core, own: [pad: .unbound, mouse: .unbound, added: .unbound])
        #expect(gestures(core, "trackpad").isSuccess)
        let own = core.mouse.gestures.profileOverride?[KeyLayer.defaultName]
        #expect(own?[pad] == nil)
        #expect(own?[mouse] == .unbound)
        #expect(own?[added] == .unbound)
        let seeds = GestureSeeds.seeds(on: core.mouse.gestures.shortcutBase)
        #expect(core.mouse.gestures.resolved[pad] == seeds[pad])
    }

    @Test("over a changed shared gesture the profile holds the seed")
    func gesturesPinTheSeed() throws {
        let core = try KeepFixture.core()
        let (pad, _) = try keys(core)
        set(core, base: [pad: .unbound])
        #expect(gestures(core, "trackpad").isSuccess)
        let seeds = GestureSeeds.seeds(on: core.mouse.gestures.shortcutBase)
        #expect(core.mouse.gestures.resolved[pad] == seeds[pad])
        #expect(
            core.mouse.gestures.base[KeyLayer.defaultName][pad] == .unbound
        )
    }

    @Test("shared restores the shared value and says who keeps their own")
    func gesturesShared() throws {
        let core = try KeepFixture.core()
        let (pad, _) = try keys(core)
        var home = KeepFixture.profile("Home")
        home.gesture = LayerGestures(
            defaultLayer: GestureMap([pad: .unbound])
        )
        try core.profiles.write(home)
        set(core, base: [pad: .unbound], own: [pad: .unbound])
        let answer = gestures(core, "trackpad", "shared")
        #expect(core.mouse.gestures.base[KeyLayer.defaultName][pad] == nil)
        let data = try #require(answer.data?.objectValue)
        #expect(data["in_effect"] == .bool(false))
        #expect(data["kept_elsewhere"] == .array([.string("Home")]))
        #expect(!gestures(core, "keyboard").isSuccess)
        #expect(!gestures(core).isSuccess)
    }

    @Test("a kept restore lasts")
    func gesturesKept() throws {
        let core = try KeepFixture.core()
        let (pad, _) = try keys(core)
        var file = try #require(core.guiConfigStore.load())
        file.gesture[KeyLayer.defaultName][pad] = .unbound
        try core.guiConfigStore.save(file)
        core.loadConfig()
        try #require(core.mouse.gestures.resolved[pad] == nil)
        let report = KeepFixture.report(
            core,
            KiwiCore.restoreGesturesCommand,
            [.string("trackpad"), .string("shared")]
        )
        let ids = (report.changes?.touched ?? []).map(\.id)
        #expect(ids.count == 1, "\(ids)")
        let kept = core.execute(
            KiwiCore.keepSettingsCommand,
            args: ids.map(JSONValue.string)
        )
        #expect(kept.isSuccess, "\(kept.error ?? "")")
        core.loadConfig()
        let seeds = GestureSeeds.seeds(on: core.mouse.gestures.shortcutBase)
        #expect(core.mouse.gestures.resolved[pad] == seeds[pad])
    }

    /// A profile's own gesture is off and kept, then restored.
    @Test(
        "a kept restore drops the profile's own gesture",
        arguments: [false, true]
    )
    func ownGestureKept(sharedMoved: Bool) throws {
        let core = try KeepFixture.core()
        try core.profiles.save(KeepFixture.profile("Work"))
        KeepFixture.load("Work", core)
        let (pad, _) = try keys(core)
        var stored = try core.profiles.read(name: "Work")
        stored.gesture = LayerGestures(
            defaultLayer: GestureMap([pad: .unbound])
        )
        try core.profiles.write(stored)
        if sharedMoved {
            // The file's shared value is another than the live one.
            var file = try #require(core.guiConfigStore.load())
            file.gesture[KeyLayer.defaultName][pad] = .unbound
            try core.guiConfigStore.save(file)
        }
        core.loadConfig()
        KeepFixture.load("Work", core)
        try #require(core.mouse.gestures.resolved[pad] == nil)
        var seeded = core.mouse.gestures.base
        seeded[KeyLayer.defaultName][pad] = nil
        core.applyGestures(
            base: seeded,
            profile: core.mouse.gestures.profileOverride,
            scrollProfile: nil
        )
        let ids =
            KeepFixture.report(
                core,
                KiwiCore.restoreGesturesCommand,
                [.string("trackpad")]
            ).changes?.touched.map(\.id) ?? []
        #expect(ids.count == 1, "\(ids)")
        let kept = core.execute(
            KiwiCore.keepSettingsCommand,
            args: ids.map(JSONValue.string)
        )
        #expect(kept.isSuccess, "\(kept.error ?? "")")
        #expect(
            try core.profiles.read(name: "Work")
                .gesture?[KeyLayer.defaultName][pad] == nil
        )
        core.loadConfig()
        KeepFixture.load("Work", core)
        let seeds = GestureSeeds.seeds(on: core.mouse.gestures.shortcutBase)
        #expect(core.mouse.gestures.resolved[pad] == seeds[pad])
    }
}
