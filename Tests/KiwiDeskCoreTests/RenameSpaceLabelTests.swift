import Foundation
import Testing

@testable import KiwiDeskCore

/// A Space rename carries the stored label of each shortcut calling
/// the Space, as a lens's and a lineup's do (#4459).
@Suite("Space rename carries shortcut labels (#4459)")
struct RenameSpaceLabelTests {
    private func key(
        _ call: SpaceLuaArg.Call,
        _ space: String,
        label: String? = nil
    ) -> KeyBinding {
        KeyBinding(
            combo: "alt+1",
            lua: "KiwiDesk.\(call.rawValue)(\(SpaceLuaArg.quote(space)))",
            kind: .navigation,
            label: label ?? SpaceLuaArg.label(call, SpaceID(space))
        )
    }

    private func renamed(_ bindings: [KeyBinding]) -> [KeyBinding] {
        var config = GuiConfig()
        config.spaces = [SpaceID("3"), SpaceID("4")]
        config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: bindings)
        ]
        #expect(config.renameSpace(from: SpaceID("3"), to: SpaceID("Mail")))
        return config.layers[0].bindings
    }

    @Test("each verb's label takes the new name")
    func everyVerb() {
        let after = renamed([
            key(.focus, "3"), key(.move, "3"), key(.moveAndFollow, "3"),
        ])
        #expect(
            after.map(\.label) == [
                "Go to Space Mail", "Move to Space Mail",
                "Move to Space Mail & follow",
            ]
        )
    }

    @Test("a sequence's end key follows too")
    func sequenceEndKey() {
        var sequence = KeyBinding.sequence(combo: "alt+k", label: "Go")
        sequence.steps = [key(.focus, "3")]
        let after = renamed([sequence])
        #expect(after[0].label == "Go")
        #expect(after[0].steps?.map(\.label) == ["Go to Space Mail"])
    }

    @Test("another Space's label and one of the user's own stay")
    func othersStay() {
        let after = renamed([
            key(.focus, "4"), key(.move, "3", label: "Post"),
        ])
        #expect(after.map(\.label) == ["Go to Space 4", "Post"])
        #expect(after[1].lua == key(.move, "Mail").lua)
    }

    @Test("a label an earlier rename left behind reads as its command")
    func staleLabel() {
        let stale = key(
            .moveAndFollow,
            "Mail",
            label: "Move to Space 3 & follow"
        )
        #expect(
            SpaceLuaArg.currentLabel(of: stale)
                == "Move to Space Mail & follow"
        )
    }
}
