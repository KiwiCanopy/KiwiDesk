import Foundation
import Testing

@testable import KiwiDeskCore

/// The layer a `shortcut.*` verb names last (#4363).
@Suite("Shortcut commands, a named layer", .serialized)
@MainActor
struct ShortcutLayerArgumentTests {
    private func core() throws -> KiwiCore {
        let core = try LayerCommandsTests.core()
        #expect(LayerCommandsTests.run(core, "layer.add", "Resize").isSuccess)
        return core
    }

    private func rows(_ core: KiwiCore, _ layer: String) throws
        -> [KeyBinding]
    {
        try #require(
            try LayerCommandsTests.layers(core, "Work").first {
                $0.name == layer
            }
        ).bindings
    }

    private func set(
        _ core: KiwiCore,
        _ chord: String,
        _ arguments: JSONValue = .array([.string("left")]),
        verb: String = "focus",
        layer: JSONValue
    ) -> CommandResponse {
        core.execute(
            "shortcut.set",
            args: [.string(chord), .string(verb), arguments, layer]
        )
    }

    @Test("a set and a remove edit the layer they name alone")
    func setAndRemove() throws {
        let core = try core()
        let bound = set(core, "ctrl+alt+9", layer: .string("Resize"))
        #expect(bound.isSuccess, "\(bound.error ?? "")")
        let isBound: (KeyBinding) -> Bool = { $0.combo == "control+option+9" }
        #expect(try rows(core, "Resize").contains(where: isBound))
        #expect(try !rows(core, KeyLayer.defaultName).contains(where: isBound))
        let plain = core.execute(
            "shortcut.remove",
            args: [.string("ctrl+alt+9")]
        )
        #expect(!plain.isSuccess)
        let removed = core.execute(
            "shortcut.remove",
            args: [.string("ctrl+alt+9"), .string("Resize")]
        )
        #expect(removed.isSuccess, "\(removed.error ?? "")")
        #expect(try !rows(core, "Resize").contains(where: isBound))
    }

    @Test("null, an empty name and an empty table read as left out")
    func defaults() throws {
        let core = try core()
        #expect(set(core, "ctrl+alt+9", layer: .null).isSuccess)
        // Lua's `{}` arrives as an empty object.
        #expect(
            set(
                core,
                "ctrl+alt+8",
                .object([:]),
                verb: "make_floating",
                layer: .string("")
            ).isSuccess
        )
        let combos = Set(try rows(core, KeyLayer.defaultName).map(\.combo))
        #expect(
            combos.isSuperset(of: ["control+option+9", "control+option+8"])
        )
    }

    @Test("an unknown layer is refused, never made")
    func unknownLayer() throws {
        let core = try core()
        #expect(
            set(core, "ctrl+alt+9", layer: .string("Gone")).error
                == "no layer named Gone in Work; add it with layer.add"
        )
        #expect(
            LayerCommandsTests.run(core, "layer.delete", "Resize").isSuccess
        )
        #expect(
            set(core, "ctrl+alt+9", layer: .string("Resize")).error
                == "no layer named Resize in Work; found in Home; "
                + "add it with layer.add"
        )
        #expect(!set(core, "ctrl+alt+9", layer: .number(3)).isSuccess)
    }

    @Test("unsaved edits refuse a named layer, not the default one")
    func unsavedDraft() throws {
        let core = try core()
        core.settingsLink.isDraftDirty = { true }
        #expect(
            set(core, "ctrl+alt+9", layer: .string("Resize")).error
                == KiwiCore.unsavedDraft
        )
        #expect(set(core, "ctrl+alt+9", layer: .string("default")).isSuccess)
    }

    @Test("every sequence verb edits the layer it names")
    func sequences() throws {
        let core = try core()
        func run(_ verb: String, _ args: [JSONValue]) {
            let answer = core.execute(verb, args: args)
            #expect(answer.isSuccess, "\(verb): \(answer.error ?? "")")
        }
        func sequence(_ layer: String) throws -> KeyBinding? {
            try rows(core, layer).first(where: \.isSequence)
        }
        let leader = JSONValue.string("ctrl+alt+9")
        let layer = JSONValue.string("Resize")
        run(
            "shortcut.set_sequence_key",
            [
                leader, .string("w,h"), .string("focus"),
                .array([.string("left")]), layer,
            ]
        )
        #expect(try sequence(KeyLayer.defaultName) == nil)
        run(
            "shortcut.name_sequence_key",
            [leader, .string(""), .string("Windows"), .null, layer]
        )
        #expect(try sequence("Resize")?.label == "Windows")
        // The CLI sends text only: null leaves the icon alone.
        for symbol in ["star", "null"] {
            run(
                "shortcut.name_sequence_key",
                [
                    leader, .string(""), .string("Windows"),
                    .string(symbol), layer,
                ]
            )
            #expect(try sequence("Resize")?.symbol == "star")
        }
        run(
            "shortcut.set_sequence_key",
            [
                leader, .string("x"), .string("make_tiled"), .array([]),
                layer,
            ]
        )
        run(
            "shortcut.remove_sequence_key",
            [leader, .string("w"), layer]
        )
        #expect(try sequence("Resize")?.steps?.count == 1)
        run("shortcut.remove_sequence", [leader, layer])
        #expect(try sequence("Resize") == nil)
    }
}
