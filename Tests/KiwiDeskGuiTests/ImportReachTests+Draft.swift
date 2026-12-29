import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An import over unsaved edits, over another import, and with no
/// profile loaded.
extension ImportReachTests {
    /// Work leaves the old shortcut out. The new one is another row,
    /// which that says nothing about.
    @Test("with no profile loaded, a swapped action reaches everyone")
    func noProfileLoaded() throws {
        let model = try makeModel(
            shared: [Self.row("alt+h", Self.left)],
            out: ["Work": ["alt+h"]],
            loading: false
        )
        try #require(model.reachProfile == nil)
        importing("alt+h", Self.right, on: model)
        #expect(model.config.layers[0].bindings.map(\.lua) == [Self.right])
        model.saveGlobals(mergingLiveSpaces: false)
        #expect(model.profileWarning == nil)
        for name in Self.names {
            #expect(try keys(model, name, Self.right) == ["alt+h"], "\(name)")
        }
    }

    @Test("a key trashed everywhere before the import stands against none")
    func trashedBefore() throws {
        let model = try makeModel(shared: [Self.key("alt+f1")])
        let row = try #require(model.config.layers[0].bindings.first)
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        importing(Self.digit, on: model)
        save(model, stored: false)
        for name in Self.names {
            #expect(try keys(model, name) == [Self.digit], "\(name)")
        }
    }

    /// The import takes the page's move back from the others, who have
    /// their key where the files say.
    @Test("a key moved before the import stays where the others have it")
    func movedBefore() throws {
        let model = try makeModel(shared: [Self.key("alt+f1")])
        model.config.layers[0].bindings[0].combo = "alt+f5"
        model.importShortcuts([
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(combo: Self.digit, lua: Self.lua),
                    KeyBinding(combo: "alt+f1", lua: Self.right),
                ]
            )
        ])
        save(model, stored: false)
        #expect(try keys(model, "Home") == [Self.digit])
        #expect(try keys(model, "Home", Self.right) == ["alt+f1"])
        for name in ["Work", "Travel"] {
            #expect(try keys(model, name) == ["alt+f1"], "\(name)")
            #expect(try keys(model, name, Self.right).isEmpty, "\(name)")
        }
    }

    @Test("a new layer's rows do not stand against each other")
    func newLayer() throws {
        let model = try makeModel(shared: [Self.key("alt+f1")])
        let app = KeybindingCatalog.appCommand("com.example.app")
        model.importShortcuts([
            KeyLayer(
                name: "Imported",
                bindings: [
                    KeyBinding(combo: "alt+a", lua: app),
                    KeyBinding(combo: "alt+s", lua: app),
                ]
            )
        ])
        #expect(model.reachEdits.reach[.key] ?? [:] == [:])
        save(model, stored: false)
        for name in Self.names {
            #expect(
                try keys(model, name, app) == ["alt+a", "alt+s"],
                "\(name)"
            )
        }
    }

    /// The action keeps its first key, so the import's is dropped, and
    /// with it the claim on the key it was to take.
    @Test("a dropped import leaves the shortcut it was put over")
    func droppedOverAnother() throws {
        let model = try makeModel(
            shared: [
                Self.row("alt+l", Self.right), Self.row("alt+h", Self.left),
            ]
        )
        let before = model.config.layers[0].bindings
        importing("alt+h", Self.right, on: model)
        #expect(model.droppedChords.map(\.dropped.combo) == ["alt+h"])
        #expect(model.config.layers[0].bindings.map(\.id) == before.map(\.id))
        #expect(
            model.config.layers[0].bindings.map(\.lua) == before.map(\.lua)
        )
        #expect(model.reachEdits.removal[.key] ?? [:] == [:])
    }

    @Test("a second key an unrelated import drops stays dropped")
    func secondKeyStaysDropped() throws {
        let model = try makeModel(
            shared: [Self.key("alt+f1"), Self.key("alt+f2")]
        )
        importing("alt+h", Self.right, on: model)
        #expect(model.droppedChords.map(\.dropped.combo) == ["alt+f2"])
        #expect(
            model.config.layers[0].bindings.map(\.combo) == [
                "alt+f1", "alt+h",
            ]
        )
    }

    /// The app's card draws every key it has, so the other one does not
    /// stand in for the one laid over.
    @Test("an app's key is back though the app has another")
    func droppedOverAnApp() throws {
        let app = KeybindingCatalog.appCommand("com.example.app")
        let model = try makeModel(
            shared: [
                Self.row("alt+l", Self.right),
                KeyBinding(combo: "alt+h", lua: app, kind: .application),
                KeyBinding(combo: "alt+k", lua: app, kind: .application),
            ]
        )
        importing("alt+h", Self.right, on: model)
        #expect(
            model.config.layers[0].bindings.map(\.combo)
                == ["alt+l", "alt+h", "alt+k"]
        )
        #expect(model.reachEdits.removal[.key] ?? [:] == [:])
    }

    @Test("a second import of the old shortcut undoes the first")
    func broughtBack() throws {
        let model = try makeModel(shared: [Self.row("alt+h", Self.left)])
        let before = model.config.layers[0].bindings.map(\.id)
        importing("alt+h", Self.right, on: model)
        #expect(model.config.layers[0].bindings.map(\.id) != before)
        importing("alt+h", Self.left, on: model)
        #expect(model.config.layers[0].bindings.map(\.id) == before)
        #expect(model.reachEdits.removal[.key] ?? [:] == [:])
        #expect(model.reachEdits.reach[.key] ?? [:] == [:])
    }
}
