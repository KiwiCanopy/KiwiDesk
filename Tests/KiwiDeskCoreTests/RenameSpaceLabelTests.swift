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
        let ok = config.renameSpace(from: SpaceID("3"), to: SpaceID("Mail"))
        #expect(ok)
        return config.layers[0].bindings
    }

    @Test("each verb's label takes the new name")
    func everyVerb() {
        let after = renamed([
            key(.focus, "3"), key(.move, "3"), key(.moveAndFollow, "3"),
            key(.moveAndFollowLineup, "3"),
        ])
        #expect(
            after.map(\.label) == [
                "Go to Space Mail", "Move to Space Mail",
                "Move to Space Mail & follow",
                "Move to Space Mail & show lineup",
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
            key(.focus, "3", label: "Go to Space for post"),
        ])
        #expect(
            after.map(\.label)
                == ["Go to Space 4", "Post", "Go to Space for post"]
        )
        #expect(after[1].lua == key(.move, "Mail").lua)
    }

    /// A page with Space 3 renamed in Settings, and its record.
    private func drafted(_ row: KeyBinding)
        -> (was: GuiConfig, page: GuiConfig, record: RenameRecord)
    {
        var was = GuiConfig()
        was.spaces = [SpaceID("3")]
        was.layers = [KeyLayer(name: KeyLayer.defaultName, bindings: [row])]
        var page = was
        let ok = page.renameSpace(from: SpaceID("3"), to: SpaceID("Mail"))
        #expect(ok)
        var record = RenameRecord()
        record.log(
            space: SpaceID("3"),
            to: SpaceID("Mail"),
            from: was,
            to: page
        )
        return (was, page, record)
    }

    /// What `name` has after the Save.
    private func labels(_ files: RuleReachSnapshot, _ name: String)
        -> [String]
    {
        let over = files.keyOverride(for: name) ?? KeyLayerOverride()
        return over.resolved(onto: files.keyBase).flatMap(\.bindings)
            .map(\.label)
    }

    @Test("rename_space carries the label (#4517)")
    func verb() {
        let layer = KeyLayer(
            name: KeyLayer.defaultName,
            bindings: [key(.move, "3")]
        )
        let desk = KeyDesk(base: [layer], overrides: [("Work", nil)])
        var files = desk.snapshot
        files.carryRenames(
            PageRenames(spaces: [SpaceID("3"): SpaceID("Mail")]),
            editing: "Work",
            isLoaded: true
        )
        #expect(labels(files, "Work") == ["Move to Space Mail"])
    }

    @Test("a profile saved as new gets the label (#4517)")
    func savedAsNew() {
        let hidden = KeyLayer(
            name: KeyLayer.defaultName,
            bindings: [key(.move, "3")]
        )
        let desk = KeyDesk(
            base: KeyDesk.layers([]),
            overrides: [
                ("Work", nil),
                ("Copy", KeyLayerOverride(layers: [hidden])),
            ]
        )
        let (was, page, record) = drafted(key(.focus, "3"))
        var files = desk.snapshot
        files.give(
            RenamedEntries(page: page, was: was, record: record),
            to: "Copy"
        )
        #expect(labels(files, "Copy") == ["Move to Space Mail"])
    }

    @Test("a rename taken back takes the label back (#4517)")
    func takenBack() {
        let (was, page, record) = drafted(key(.focus, "3"))
        let back = record.takingSpacesBack(page, names: PageRenames())
        #expect(back.layers == was.layers)
        #expect(back.layers[0].bindings[0].label == "Go to Space 3")
        #expect(record.unrenaming(page).layers == was.layers)
    }
}
