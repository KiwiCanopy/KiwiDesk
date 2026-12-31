import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiHub's `desktops` side became `spaces` (#4527): the stored call
/// and the two `kiwihub` keys cross at every home of a stored value.
/// Fixtures are the encoder's own output, stamped below the step.
@Suite("KiwiHub's Spaces side migration (#4527)")
struct SpacesSideMigrationTests {
    /// The formats before the step, spelled, so a bump cannot move
    /// the fixtures with it.
    private let guiBefore = 32
    private let profileBefore = 53
    private let bundleBefore = 66

    private static let old = "kiwihub.show(\"desktops\")"
    private static let new = "kiwihub.show(\"spaces\")"
    /// Lua that only contains the call: the user's own script.
    private static let script = "kiwihub.show(\"desktops\"); print(1)"

    private let swipe = GestureKey(.swipe3, [.control, .option])
    private let tap = GestureKey(.tap4)

    private var layers: [KeyLayer] {
        [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "control+option+o",
                        lua: Self.old,
                        kind: .navigation
                    ),
                    KeyBinding(combo: "f1", lua: Self.script),
                    KeyBinding(
                        combo: "f2",
                        kind: .sequence,
                        steps: [KeyBinding(combo: "o", lua: Self.old)]
                    ),
                ]
            ),
            KeyLayer(
                name: "Coding",
                bindings: [KeyBinding(combo: "f3", lua: Self.old)]
            ),
        ]
    }

    /// A direction's action and a whole one, in the second layer.
    private var gestures: LayerGestures {
        let action = LuaAction(lua: Self.old)
        return LayerGestures([
            "Coding": GestureMap([
                swipe: .bound(.split(GestureSplit(arms: [.up: action]))),
                tap: .bound(.run(action)),
            ])
        ])
    }

    private var config: GuiConfig {
        var config = GuiConfig()
        config.format = guiBefore
        config.layers = layers
        config.gesture = gestures
        config.appWide = AppWideSettings()
        config.appWide?.kiwiHubSides = KiwiHubSides(
            order: ["desktops", "later", "view"],
            enabled: ["desktops": false, "later": false]
        )
        return config
    }

    private var profile: Profile {
        Profile(
            format: profileBefore,
            name: "Work",
            monitorSets: [],
            screenCounts: [1],
            spaceModes: [:],
            settings: TilingSettings(),
            layers: KeyLayerOverride(layers: layers),
            gesture: gestures
        )
    }

    private func encoded(_ value: some Encodable) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(value)
    }

    private func migrated<T: Codable>(_ value: T) throws -> T {
        let data = try encoded(value)
        #expect(String(decoding: data, as: UTF8.self).contains("desktops"))
        let out = try #require(ConfigMigration.migrated(data))
        return try JSONDecoder().decode(T.self, from: out)
    }

    private func expectCrossed(_ layers: [KeyLayer]?) throws {
        let layers = try #require(layers)
        try #require(layers.count == 2)
        let rows = layers[0].bindings
        try #require(rows.count == 3)
        #expect(rows[0].lua == Self.new)
        #expect(rows[1].lua == Self.script)
        #expect(rows[2].steps?.map(\.lua) == [Self.new])
        #expect(layers[1].bindings.map(\.lua) == [Self.new])
    }

    private func expectCrossed(_ gestures: LayerGestures?) {
        let action = LuaAction(lua: Self.new)
        #expect(
            gestures
                == LayerGestures([
                    "Coding": GestureMap([
                        swipe: .bound(
                            .split(GestureSplit(arms: [.up: action]))
                        ),
                        tap: .bound(.run(action)),
                    ])
                ])
        )
    }

    private func expectCrossed(_ appWide: AppWideSettings?) throws {
        let sides = try #require(appWide).kiwiHubSides
        #expect(sides.order == ["spaces", "later", "view"])
        #expect(sides.enabled == ["spaces": false, "later": false])
        #expect(!sides.shown.contains(.spaces), "an off side stays off")
    }

    /// The step's literals open the side there is today.
    @Test("the new call is the side's own")
    func newCallIsTheSides() {
        #expect(KiwiHubSide(boundLua: Self.new) == .spaces)
        #expect(KiwiHubSide(boundLua: Self.old) == nil)
    }

    @Test("gui.json's shortcuts, gestures and sides cross")
    func guiCrosses() throws {
        let out = try migrated(config)
        #expect(out.format == GuiConfig.currentFormat)
        try expectCrossed(out.layers)
        expectCrossed(out.gesture)
        try expectCrossed(out.appWide)
    }

    @Test("a profile's overrides cross")
    func profileCrosses() throws {
        let out = try migrated(profile)
        try expectCrossed(out.layers?.layers)
        expectCrossed(out.gesture)
    }

    @Test("a backup's config and inline profiles cross")
    func bundleCrosses() throws {
        let out = try migrated(
            SetupBundle(
                format: bundleBefore,
                writtenBy: "test",
                config: config,
                profiles: [profile],
                palettes: []
            )
        )
        try expectCrossed(out.config?.layers)
        expectCrossed(out.config?.gesture)
        try expectCrossed(out.config?.appWide)
        try expectCrossed(out.profiles.first?.layers?.layers)
        expectCrossed(out.profiles.first?.gesture)
    }

    /// A Space named "desktops", unsorted keys and `0.40`: what a
    /// wider rename or the re-encoder would change.
    private func file(call: String, side: String) -> String {
        """
        {
            "ratio": 0.40,
            "spaces": [ "desktops", "1" ],
            "layers": [ { "name": "default", "bindings": [
                { "lua": "\(call)", "combo": "f1" }
            ] } ],
            "kiwihub": { "side_order": [ "view", "\(side)" ],
                "side": { "\(side)": false } },
            "format": \(guiBefore)
        }
        """
    }

    @Test("the rename is surgical")
    func renameIsSurgical() throws {
        let before = file(
            call: "kiwihub.show(\\\"desktops\\\")",
            side: "desktops"
        )
        let out = try #require(
            ConfigMigration.migratingDesktopsSideOntoSpaces(
                Data(before.utf8)
            )
        )
        let after = file(call: "kiwihub.show(\\\"spaces\\\")", side: "spaces")
        #expect(String(decoding: out, as: UTF8.self) == after)
        #expect(ConfigMigration.migratingDesktopsSideOntoSpaces(out) == nil)
    }

    @Test("a switch already stored for spaces keeps its value")
    func storedSpacesWins() throws {
        let text = """
            { "kiwihub": { "side": { "desktops": false, "spaces": true } } }
            """
        let out = try #require(
            ConfigMigration.migratingDesktopsSideOntoSpaces(Data(text.utf8))
        )
        let root = try #require(
            JSONSerialization.jsonObject(with: out) as? [String: Any]
        )
        let group = try #require(root["kiwihub"] as? [String: Any])
        #expect(group["side"] as? [String: Bool] == ["spaces": true])
        // One key, not one spelled twice.
        let spelled =
            String(decoding: out, as: UTF8.self)
            .components(separatedBy: "\"spaces\"").count - 1
        #expect(spelled == 1)
    }
}
