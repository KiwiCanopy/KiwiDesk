import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A reload hands an unchanged binding the id its row already has, so
/// the row being edited outlives a Save (#4152).
@Suite("A reload keeps binding ids (#4152)", .serialized)
@MainActor
struct KeepBindingIDsTests {
    private static let layer = KeyLayer.defaultName

    private static func tea(_ lua: String = "tea()") -> KeyBinding {
        KeyBinding(combo: "ctrl+alt+t", lua: lua, desc: "Tea timer")
    }

    private static func sequence() -> KeyBinding {
        KeyBinding(
            combo: "ctrl+alt+w",
            kind: .sequence,
            label: "Windows",
            steps: [KeyBinding(combo: "h", lua: "left()")]
        )
    }

    @Test("a model reload keeps every equal binding's id, steps included")
    func reloadKeeps() throws {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: Self.layer,
                bindings: [Self.tea(), Self.sequence()]
            )
        ]
        try core.guiConfigStore.save(config)
        let model = makeTestModel(core: core)
        model.reload()
        let before = model.config.layers[0].bindings
        try #require(before.count == 2)
        // What the file decodes to carries other ids.
        let decoded = core.loadGuiConfig().layers[0].bindings
        #expect(decoded.map(\.id) != before.map(\.id))
        model.reload()
        let after = model.config.layers[0].bindings
        #expect(after.map(\.id) == before.map(\.id))
        #expect(after[1].steps?.map(\.id) == before[1].steps?.map(\.id))
        #expect(!model.isDirty)
    }

    @Test("a changed binding gets no old id, and its content is the new")
    func changedIsNew() {
        let old = [KeyLayer(name: Self.layer, bindings: [Self.tea()])]
        var new = [
            KeyLayer(name: Self.layer, bindings: [Self.tea("coffee()")])
        ]
        new.keepIDs(of: old)
        #expect(new[0].bindings[0].id != old[0].bindings[0].id)
        #expect(new[0].bindings[0].lua == "coffee()")
    }

    @Test("a binding with new words alone keeps its id, not its words")
    func rewordedKeepsItsID() {
        let old = [KeyLayer(name: Self.layer, bindings: [Self.tea()])]
        var row = Self.tea()
        row.desc = "Coffee timer"
        var new = [KeyLayer(name: Self.layer, bindings: [row])]
        new.keepIDs(of: old)
        #expect(new[0].bindings[0].id == old[0].bindings[0].id)
        #expect(new[0].bindings[0].desc == "Coffee timer")
    }

    @Test("a binding on a new chord keeps its id, but not two of them")
    func movedKeepsItsID() {
        func on(_ chords: [String]) -> [KeyLayer] {
            let rows = chords.map { KeyBinding(combo: $0, lua: "tea()") }
            return [KeyLayer(name: Self.layer, bindings: rows)]
        }
        let old = on(["ctrl+alt+t", "ctrl+alt+u"])
        var one = on(["ctrl+alt+t", "ctrl+alt+v"])
        one.keepIDs(of: old)
        #expect(one[0].bindings.map(\.id) == old[0].bindings.map(\.id))
        #expect(one[0].bindings.map(\.combo) == ["ctrl+alt+t", "ctrl+alt+v"])
        // Which is which cannot be told, so neither is either.
        var both = on(["ctrl+alt+v", "ctrl+alt+w"])
        both.keepIDs(of: old)
        let ids = Set(old[0].bindings.map(\.id))
        #expect(ids.isDisjoint(with: both[0].bindings.map(\.id)))
    }

    /// A sync reads the draft's ids first, then the opened page's.
    @Test("ids taken twice over never put one on two rows")
    func keptTwiceStaysUnique() throws {
        func layer(_ rows: [KeyBinding]) -> [KeyLayer] {
            [KeyLayer(name: Self.layer, bindings: rows)]
        }
        let opened = layer([Self.tea()])
        // The draft gave that key another action; the other Mac added
        // a key of that action and left this one alone.
        var drafted = opened
        drafted[0].bindings[0].lua = "coffee()"
        var theirs = layer([
            KeyBinding(combo: "ctrl+alt+p", lua: "coffee()"), Self.tea(),
        ])
        theirs.keepIDs(of: drafted)
        let id = opened[0].bindings[0].id
        try #require(theirs[0].bindings[0].id == id)
        theirs.keepIDs(of: opened)
        #expect(theirs[0].bindings[1].id == id)
        #expect(theirs[0].bindings[0].id != id)
    }

    @Test("two equal bindings keep two ids")
    func twins() {
        let old = [
            KeyLayer(name: Self.layer, bindings: [Self.tea(), Self.tea()])
        ]
        var new = [
            KeyLayer(name: Self.layer, bindings: [Self.tea(), Self.tea()])
        ]
        new.keepIDs(of: old)
        #expect(new[0].bindings.map(\.id) == old[0].bindings.map(\.id))
    }

    @Test("a moved binding keeps its id, another layer's gives none")
    func movesAndLayers() {
        let old = [
            KeyLayer(
                name: Self.layer,
                bindings: [Self.tea(), Self.sequence()]
            )
        ]
        var new = [
            KeyLayer(name: "Gaming", bindings: [Self.tea()]),
            KeyLayer(
                name: Self.layer,
                bindings: [Self.sequence(), Self.tea()]
            ),
        ]
        new.keepIDs(of: old)
        #expect(new[0].bindings[0].id != old[0].bindings[0].id)
        #expect(
            new[1].bindings.map(\.id)
                == old[0].bindings.reversed().map(\.id)
        )
    }
}
