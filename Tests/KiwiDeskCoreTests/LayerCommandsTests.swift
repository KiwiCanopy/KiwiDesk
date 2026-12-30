import Foundation
import Testing

@testable import KiwiDeskCore

/// The `layer.*` verbs and `switch_layer` (#4367): the live profile's
/// layers, saved at once, refused beside unsaved edits.
@Suite("Layer commands", .serialized)
@MainActor
struct LayerCommandsTests {
    /// "Work" live beside "Home", both on the shared layers.
    static func core() throws -> KiwiCore {
        let core = try KeepFixture.core()
        try core.profiles.write(KeepFixture.profile("Home"))
        // The keys run on the VM a config load boots.
        try core.saveGuiConfig(
            try #require(core.guiConfigStore.load()),
            keepingLiveModesExcept: []
        )
        return core
    }

    static func run(
        _ core: KiwiCore,
        _ command: String,
        _ args: String...
    ) -> CommandResponse {
        core.execute(command, args: args.map(JSONValue.string))
    }

    static func layers(_ core: KiwiCore, _ profile: String) throws
        -> [KeyLayer]
    {
        try #require(core.ruleReachSnapshot()).storedKeyLayers(for: profile)
    }

    private func names(_ core: KiwiCore, _ profile: String) throws
        -> [String]
    {
        try Self.layers(core, profile).map(\.name)
    }

    private func layer(
        _ core: KiwiCore,
        _ name: String,
        in profile: String
    ) throws -> KeyLayer {
        try #require(
            try Self.layers(core, profile).first { $0.name == name }
        )
    }

    @Test("an added layer is every profile's, with the chrome rows")
    func add() throws {
        let core = try Self.core()
        let added = Self.run(core, "layer.add", " Resize ", "arrow.up")
        #expect(added.isSuccess, "\(added.error ?? "")")
        #expect(added.data?.objectValue?["rejoined"] == .bool(false))
        for profile in ["Work", "Home"] {
            let layer = try layer(core, "Resize", in: profile)
            #expect(layer.icon == "arrow.up")
            #expect(
                Set(layer.bindings.map(\.lua))
                    == Set(DefaultKeybindings.appChromeRows().map(\.lua))
            )
        }
        #expect(!Self.run(core, "layer.add", "Resize").isSuccess)
        // It registers at once.
        #expect(Self.run(core, "switch_layer", "Resize").isSuccess)
        #expect(core.keys.currentLayer == "Resize")
    }

    @Test("a profile that left a shared layer joins it again")
    func rejoin() throws {
        let core = try Self.core()
        #expect(Self.run(core, "layer.add", "Resize", "star").isSuccess)
        #expect(Self.run(core, "layer.delete", "Resize").isSuccess)
        #expect(try !names(core, "Work").contains("Resize"))
        let again = Self.run(core, "layer.add", "Resize", "moon")
        #expect(again.data?.objectValue?["rejoined"] == .bool(true))
        #expect(try layer(core, "Resize", in: "Work").icon == "star")
        #expect(try layer(core, "Resize", in: "Home").icon == "star")
    }

    @Test("a rename moves the layer, its switches and its gestures")
    func rename() throws {
        let core = try Self.core()
        #expect(Self.run(core, "layer.add", "Resize").isSuccess)
        #expect(Self.run(core, "layer.add", "Other").isSuccess)
        let bound = core.execute(
            "shortcut.set",
            args: [
                .string("ctrl+alt+r"), .string("switch_layer"),
                .array([.string("Resize")]),
            ]
        )
        #expect(bound.isSuccess, "\(bound.error ?? "")")
        #expect(Self.run(core, "switch_layer", "Resize").isSuccess)
        var maps = core.mouse.gestures.base
        maps["Resize"] = Self.gestures(core)["Resize"]
        let map = maps["Resize"]
        core.applyGestures(base: maps, profile: maps, scrollProfile: nil)
        var switches: [[String]] = []
        core.keys.onLayerChange = { switches.append([$0, $1]) }

        let renamed = Self.run(core, "layer.rename", "Resize", "Size")
        #expect(renamed.isSuccess, "\(renamed.error ?? "")")
        #expect(
            renamed.data?.objectValue?["profiles"]
                == .array([.string("Home"), .string("Work")])
        )
        // It never stopped running.
        #expect(switches == [["Resize", "Size"]])
        #expect(core.mouse.gestures.profileOverride?["Size"] == map)
        for profile in ["Work", "Home"] {
            #expect(try !names(core, profile).contains("Resize"))
            let base = try layer(core, KeyLayer.defaultName, in: profile)
            #expect(
                base.bindings.contains {
                    $0.lua == KeyLayerEdits.switchLua("Size")
                }
            )
        }
        #expect(core.keys.currentLayer == "Size")
        #expect(core.mouse.gestures.base["Size"] == map)
        #expect(!core.mouse.gestures.base.layers.contains("Resize"))

        for (old, new) in [
            ("Size", "Other"), ("Size", KeyLayer.defaultName),
            (KeyLayer.defaultName, "Base"), ("Gone", "New"),
        ] {
            #expect(
                !Self.run(core, "layer.rename", old, new).isSuccess,
                "\(old) to \(new)"
            )
        }
    }

    @Test("an icon is any text, and an empty one clears it")
    func icon() throws {
        let core = try Self.core()
        #expect(Self.run(core, "layer.add", "Resize").isSuccess)
        #expect(
            Self.run(core, "layer.set_icon", "Resize", "R")
                .data?.objectValue?["profiles"]
                == .array([.string("Home"), .string("Work")])
        )
        #expect(try layer(core, "Resize", in: "Work").icon == "R")
        #expect(try layer(core, "Resize", in: "Home").icon == "R")
        #expect(!Self.run(core, "layer.set_icon", "Resize").isSuccess)
        #expect(Self.run(core, "layer.set_icon", "Resize", "").isSuccess)
        #expect(try layer(core, "Resize", in: "Work").icon == nil)
        #expect(
            Self.run(core, "layer.set_icon", KeyLayer.defaultName, "star")
                .isSuccess
        )
        #expect(!Self.run(core, "layer.set_icon", "Gone", "star").isSuccess)
    }

    @Test("a delete takes the live profile's, or every one's")
    func delete() throws {
        let core = try Self.core()
        #expect(Self.run(core, "layer.add", "Resize").isSuccess)
        #expect(Self.run(core, "switch_layer", "Resize").isSuccess)
        let one = Self.run(core, "layer.delete", "Resize")
        #expect(
            one.data?.objectValue?["still_in"] == .array([.string("Home")])
        )
        #expect(core.keys.currentLayer == KeyLayer.defaultName)
        #expect(try names(core, "Home").contains("Resize"))
        // The live profile need not have it for a delete everywhere.
        let refused = Self.run(core, "layer.delete", "Resize", "all")
        #expect(!refused.isSuccess)
        let every = Self.run(core, "layer.delete", "Resize", "every_profile")
        #expect(every.data?.objectValue?["still_in"] == .array([]))
        for profile in ["Work", "Home"] {
            #expect(try !names(core, profile).contains("Resize"))
        }
        #expect(
            !Self.run(core, "layer.delete", KeyLayer.defaultName).isSuccess
        )
        #expect(
            !Self.run(core, "layer.delete", "Resize", "every_profile")
                .isSuccess
        )
    }

    @Test("unsaved edits and a Lua config refuse every edit")
    func refusals() throws {
        let core = try Self.core()
        #expect(Self.run(core, "layer.add", "Resize").isSuccess)
        let before = try Self.layers(core, "Work")
        let edits = Self.edits.map { ($0[0], Array($0.dropFirst())) }
        core.settingsLink.isDraftDirty = { true }
        for (verb, args) in edits {
            let refused = core.execute(
                verb,
                args: args.map(JSONValue.string)
            )
            #expect(refused.error == KiwiCore.unsavedDraft, "\(verb)")
        }
        core.settingsLink.isDraftDirty = { false }
        #expect(
            try Self.layers(core, "Work").map(\.name)
                == before.map(\.name)
        )
        let lua = try KeepFixture.core(gui: false)
        for (verb, args) in edits {
            let refused = lua.execute(verb, args: args.map(JSONValue.string))
            #expect(
                refused.error == KiwiCore.noShortcutPageReason("layer"),
                "\(verb)"
            )
        }
    }

    static let edits = [
        ["layer.add", "New"], ["layer.rename", "Resize", "New"],
        ["layer.set_icon", "Resize", "star"], ["layer.delete", "Resize"],
    ]

    /// The live gestures with one of Resize's own.
    static func gestures(_ core: KiwiCore) -> LayerGestures {
        var maps = core.mouse.gestures.base
        maps["Resize"] = GestureMap([
            GestureKey(.tap4): .bound(
                .run(
                    LuaAction(
                        lua: "KiwiDesk.focus(\"left\")",
                        kind: .navigation
                    )
                )
            )
        ])
        return maps
    }

    @Test("switch_layer refuses a layer nothing defines")
    func switchRefuses() throws {
        let core = try Self.core()
        #expect(
            Self.run(core, "switch_layer", "no_such_layer").error
                == "unknown layer: no_such_layer"
        )
        #expect(!core.execute("switch_layer", args: []).isSuccess)
        #expect(Self.run(core, "switch_layer", "default").isSuccess)
    }
}
