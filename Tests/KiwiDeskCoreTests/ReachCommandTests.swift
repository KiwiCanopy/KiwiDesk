import Foundation
import Testing

@testable import KiwiDeskCore

/// `set_reach` (#4369): the profiles a row applies to, picked as the
/// checklist in Settings picks them and saved at once.
@Suite("set_reach", .serialized)
@MainActor
struct ReachCommandTests {
    typealias Layers = LayerCommandsTests

    private func reach(_ core: KiwiCore, _ words: String...)
        -> CommandResponse
    {
        core.execute("set_reach", args: words.map(JSONValue.string))
    }

    private func names(_ answer: CommandResponse, _ key: String) -> [String] {
        (answer.data?.objectValue?[key]?.arrayValue ?? [])
            .compactMap(\.stringValue)
    }

    /// Work runs `off` of its own over the shared default.
    private func wrapping() throws -> KiwiCore {
        let core = try Layers.core()
        var work = try core.profiles.read(name: "Work")
        work.focusWrap = .off
        try core.profiles.write(work)
        KeepFixture.load("Work", core)
        try #require(core.focusWrap.profileOverride == .off)
        return core
    }

    private func wrap(_ core: KiwiCore, _ profile: String) throws
        -> FocusWrap?
    {
        try core.profiles.read(name: profile).focusWrap
    }

    // MARK: - A setting

    @Test("a list gives the named profiles the live one's value")
    func list() throws {
        let core = try wrapping()
        try core.profiles.write(KeepFixture.profile("Third"))
        let answer = reach(core, "/focus_wrap", "Work", "Home")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(try wrap(core, "Home") == .off)
        #expect(try wrap(core, "Third") == nil)
        #expect(names(answer, "profiles") == ["Home", "Work"])
        #expect(names(answer, "differing") == ["Third"])
        #expect(names(answer, "rule_profiles") == ["Home"])
        #expect(answer.data?.objectValue?["reach"] == .string("profiles"))
    }

    /// No value moves, but both files now hold it (#4448).
    @Test("a list names each profile whose value became its own")
    func listWithoutAMove() throws {
        let core = try Layers.core()
        try core.profiles.write(KeepFixture.profile("Third"))
        let answer = reach(core, "/focus_wrap", "Work", "Home")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(try wrap(core, "Home") != nil)
        #expect(try wrap(core, "Third") == nil)
        #expect(names(answer, "rule_profiles").sorted() == ["Home", "Work"])
    }

    @Test("shared moves the value to the base, live too")
    func shared() throws {
        let core = try wrapping()
        let answer = reach(core, "/focus_wrap", "shared")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(answer.data?.objectValue?["reach"] == .string("shared"))
        #expect(core.guiConfigStore.load()?.focusWrap == .off)
        #expect(try wrap(core, "Work") == nil)
        // The running values follow, or the next save undoes it.
        #expect(core.focusWrap.base == .off)
        #expect(core.focusWrap.profileOverride == nil)
    }

    @Test("a profile named after shared gives its own value up")
    func joining() throws {
        let core = try wrapping()
        for name in ["Home", "Third"] {
            var profile = KeepFixture.profile(name)
            profile.focusWrap = .thisScreen
            try core.profiles.write(profile)
        }
        let answer = reach(core, "/focus_wrap", "shared", "Home")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(try wrap(core, "Home") == nil)
        #expect(try wrap(core, "Third") == .thisScreen)
        #expect(names(answer, "differing") == ["Third"])
    }

    @Test("the tiling toggle's value moves, live too")
    func tiling() throws {
        let core = try Layers.core()
        var work = try core.profiles.read(name: "Work")
        work.settings.tiling.start = false
        try core.profiles.write(work)
        KeepFixture.load("Work", core)
        let answer = reach(core, "/app_wide/tiling/start_global", "shared")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(core.appWide.tilingStartGlobal == false)
        #expect(core.tiler.settings.tiling.start == nil)
        #expect(
            try core.profiles.read(name: "Work").settings.tiling.start == nil
        )
    }

    /// The write reads all three values of the file again.
    @Test("an unkept change to another tiling value refuses")
    func unkeptTiling() throws {
        let core = try Layers.core()
        var work = try core.profiles.read(name: "Work")
        work.settings.tiling.start = false
        try core.profiles.write(work)
        KeepFixture.load("Work", core)
        core.tiler.settings.tiling.offHidesBars = true
        let answer = reach(core, "/app_wide/tiling/start_global", "shared")
        #expect(answer.error?.contains("off_hides_bars") == true)
        #expect(core.tiler.settings.tiling.offHidesBars == true)
        #expect(
            try core.profiles.read(name: "Work").settings.tiling.start
                == false
        )
    }

    @Test("a float rule goes with every rule of its app")
    func floatRules() throws {
        let core = try Layers.core()
        var work = try core.profiles.read(name: "Work")
        let rules = ["com.example.app", "com.example.app:Info"]
        work.floatRules = RuleListOverride(
            rules: Dictionary(rules.map { ($0, true) }) { $1 }
        )
        try core.profiles.write(work)
        KeepFixture.load("Work", core)
        let answer = reach(
            core,
            "/float_rules/com.example.app",
            "Work",
            "Home"
        )
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        let table = try #require(core.ruleReachSnapshot()).floatRules
        #expect(
            table.resolved("com.example.app", for: "Home")?.count == 2
        )
    }

    // MARK: - Shortcuts and layers

    @Test("a shortcut goes to the profiles named, by the id a list gives")
    func shortcut() throws {
        let core = try Layers.core()
        var work = try core.profiles.read(name: "Work")
        work.layers = KeyLayerOverride(
            layers: [
                KeyLayer(
                    name: KeyLayer.defaultName,
                    bindings: [
                        KeyBinding(combo: "control+option+y", lua: "own()")
                    ]
                )
            ]
        )
        try core.profiles.write(work)
        let listed = core.execute("shortcut.list", args: []).data
        let rows =
            listed?.objectValue?["layers"]?.arrayValue?.first?
            .objectValue?["shortcuts"]?.arrayValue ?? []
        let id = try #require(
            rows.compactMap(\.objectValue)
                .first { $0["lua"] == .string("own()") }?["id"]?.stringValue
        )
        #expect(id == "/shortcuts/default/control+option+y")
        func has(_ profile: String) throws -> Bool {
            try Layers.layers(core, profile).flatMap(\.bindings).contains {
                $0.lua == "own()"
            }
        }
        #expect(try !has("Home"))
        let answer = reach(core, id, "Work", "Home")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(try has("Home"))
        #expect(names(answer, "profiles") == ["Home", "Work"])
        let every = reach(core, id, "shared")
        #expect(every.data?.objectValue?["reach"] == .string("shared"))
        let base = try #require(core.guiConfigStore.load()).layers
        #expect(base.flatMap(\.bindings).contains { $0.lua == "own()" })
    }

    @Test("a key sequence's chord is neither taken nor given up")
    func sequenceClash() throws {
        let core = try Layers.core()
        for (name, row) in [
            ("Work", KeyBinding(combo: "control+option+y", lua: "own()")),
            (
                "Home",
                KeyBinding.sequence(
                    combo: "control+option+y",
                    label: "Go",
                    steps: [KeyBinding(combo: "f", lua: "f()")]
                )
            ),
        ] {
            var profile = try core.profiles.read(name: name)
            profile.layers = KeyLayerOverride(
                layers: [
                    KeyLayer(name: KeyLayer.defaultName, bindings: [row])
                ]
            )
            try core.profiles.write(profile)
        }
        let before = try Layers.layers(core, "Home")
        let answer = reach(
            core,
            "/shortcuts/default/control+option+y",
            "Work",
            "Home"
        )
        #expect(
            answer.error?.contains("key sequence") == true,
            "\(answer.error ?? "succeeded")"
        )
        #expect(try Layers.layers(core, "Home") == before)
    }

    @Test("a layer's list is who has it")
    func layer() throws {
        let core = try Layers.core()
        #expect(Layers.run(core, "layer.add", "Resize").isSuccess)
        func has(_ profile: String) throws -> Bool {
            try Layers.layers(core, profile).contains { $0.name == "Resize" }
        }
        let alone = reach(core, "/layers/Resize", "Work")
        #expect(alone.isSuccess, "\(alone.error ?? "")")
        #expect(try has("Work"))
        #expect(try !has("Home"))
        #expect(names(alone, "rule_profiles") == ["Home"])
        let id = try #require(
            try Layers.layers(core, "Work").first { $0.name == "Resize" }?
                .bindings.first?.combo
        )
        let row = "/shortcuts/Resize/" + id
        #expect(
            reach(core, row, "Work", "Home").error
                == "Home has no layer named Resize"
        )
        #expect(
            reach(core, row, "shared").error?.contains("not a shared layer")
                == true
        )
        #expect(reach(core, "/layers/Resize", "shared", "Home").isSuccess)
        #expect(try has("Home"))
        #expect(!reach(core, "/layers/default", "Work").isSuccess)
    }

    // MARK: - Refusals

    @Test("a refused call writes nothing")
    func refusals() throws {
        let core = try wrapping()
        let id = "/focus_wrap"
        let refused: [([String], String)] = [
            ([id], "expected an id"),
            (["focus_wrap", "Work"], "unknown id: focus_wrap"),
            (["/no_such", "Work"], "unknown id: /no_such"),
            (["/app_rules/com.none", "Work"], "unknown id: "),
            (["/shared/focus_wrap", "Work"], "without /shared"),
            (["/scroll_gesture/step_length", "shared"], "step length"),
            ([id, "Work", "Nobody"], "unknown profile: Nobody"),
            ([id, "Home"], "must name Work"),
        ]
        for (words, reason) in refused {
            let answer = core.execute(
                "set_reach",
                args: words.map(JSONValue.string)
            )
            #expect(
                answer.error?.contains(reason) == true,
                "\(words): \(answer.error ?? "succeeded")"
            )
        }
        #expect(try wrap(core, "Home") == nil)
        #expect(try wrap(core, "Work") == .off)
    }

    @Test("an unsaved change refuses, a kept or reverted one does not")
    func unsaved() throws {
        let core = try wrapping()
        #expect(
            Layers.run(core, "set_mode_cycle", "bsp", "stack").isSuccess
        )
        let answer = reach(core, "/focus_wrap", "Work", "Home")
        #expect(answer.error?.contains("mode_cycle") == true)
        #expect(try wrap(core, "Home") == nil)
        core.modeCycle.profileOverride =
            try core.profiles.read(name: "Work").modeCycle
        core.settingsLink.isDraftDirty = { true }
        #expect(
            reach(core, "/focus_wrap", "Work", "Home").error
                == KiwiCore.unsavedDraft
        )
        #expect(try wrap(core, "Home") == nil)
        core.settingsLink.isDraftDirty = { false }
        #expect(reach(core, "/focus_wrap", "Work", "Home").isSuccess)
    }

    @Test("a config init.lua owns refuses")
    func luaOwned() throws {
        let core = try KeepFixture.core(gui: false)
        #expect(!reach(core, "/focus_wrap", "shared").isSuccess)
    }
}
