import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A layer deleted here and added again in a draft that renames what its
/// gestures and shortcuts name (#4575): Work follows, Home keeps.
extension LayerSwitchGestureDraftTests {
    /// Home still has a Space "1".
    @Test(
        "a layer added back follows a Space renamed in the same draft",
        arguments: [false, true]
    )
    func rejoinedLayerFollowsASpaceRename(renamedFirst: Bool) throws {
        func focus(_ space: String) -> LuaAction {
            LuaAction(
                lua: "KiwiDesk.focus_space(\"\(space)\")",
                kind: .navigation
            )
        }
        let gestures = onTap(.run(focus("1")), layer: "Coding")
        let model = try model(gestures)
        if renamedFirst { #expect(model.renameSpace(from: "1", to: "Web")) }
        model.deleteLayer("Coding", .here)
        rejoin(model, "Coding")
        if !renamedFirst { #expect(model.renameSpace(from: "1", to: "Web")) }
        #expect(page(model, "Coding") == .run(focus("Web")))
        #expect(model.savedGestures() == model.config.gesture)
        #expect(try stored(model, "Work", "Coding") == .run(focus("Web")))
        #expect(try stored(model, "Home", "Coding") == .run(focus("1")))
    }

    /// Work's own map turned the shared gesture off, and the whole
    /// layers' way back finds it under the lineup's new name too.
    @Test(
        "layers put back whole leave no gesture on a renamed lineup",
        arguments: [false, true]
    )
    func wholeRevertFollowsALineupRename(renamedFirst: Bool) throws {
        func focus(_ lineup: String) -> GestureAction {
            .run(LuaAction(lua: LineupLuaArg.focus(lineup), kind: .navigation))
        }
        let model = try model(
            onTap(focus("Desk"), layer: "Coding"),
            own: LayerGestures(["Coding": GestureMap([tap: .unbound])])
        )
        let desk = try #require(Lineup(name: "Desk", count: 1, cells: [:]))
        // Home keeps the old name only where it has such a lineup.
        var home = profile("Home")
        home.lineups = [desk]
        try model.core.profiles.write(home)
        model.reload()
        let saved = model.config.gesture
        model.config.lineups = [desk]
        func rename() {
            #expect(model.renameLineup(from: "Desk", to: "Office"))
        }
        if renamedFirst { rename() }
        model.deleteLayer("Coding", .here)
        rejoin(model, "Coding")
        if !renamedFirst { rename() }
        #expect(page(model, "Coding") == nil)
        #expect(model.savedGestures() == model.config.gesture)
        #expect(try stored(model, "Home", "Coding") == focus("Desk"))
        model.takeTheirs(.shortcuts(.layers))
        #expect(model.config.gesture == saved)
        #expect(try stored(model, "Work", "Coding") == nil)
        #expect(try stored(model, "Home", "Coding") == focus("Desk"))
    }

    /// "Web" is a name a deleted Space left behind in the second row, so
    /// the rename gives both rows one action.
    @Test(
        "a layer added back has one key for a renamed Space",
        arguments: [false, true]
    )
    func rejoinedShortcutsFollowASpaceRename(leftover: Bool) throws {
        func row(_ key: String, _ space: String) -> KeyBinding {
            KeyBinding(
                combo: "ctrl+alt+\(key)",
                lua: "KiwiDesk.focus_space(\"\(space)\")",
                kind: .navigation
            )
        }
        let model = try model(LayerGestures())
        var config = try #require(model.core.guiConfigStore.load())
        let at = try #require(
            config.layers.firstIndex { $0.name == "Coding" }
        )
        let files = [row("1", "1")] + (leftover ? [row("w", "Web")] : [])
        config.layers[at].bindings = files
        try model.core.guiConfigStore.save(config)
        model.reload()
        func rows(_ layers: [KeyLayer]) -> [String] {
            layers.first { $0.name == "Coding" }?.bindings
                .map { "\($0.combo) \($0.lua)" } ?? []
        }
        let had = rows([KeyLayer(name: "Coding", bindings: files)])
        #expect(model.renameSpace(from: "1", to: "Web"))
        let page = rows(model.config.layers)
        #expect(page.count == 1)
        let renamed = try #require(model.encodedReach)
        model.deleteLayer("Coding", .here)
        rejoin(model, "Coding")
        #expect(rows(model.config.layers) == page)
        let encoded = try #require(model.encodedReach)
        // The files as the rename alone leaves them (#4582).
        #expect(rows(encoded.keyBase) == rows(renamed.keyBase))
        #expect(rows(encoded.storedKeyLayers(for: "Home")) == had)
        #expect(
            rows(encoded.storedKeyLayers(for: "Work"))
                == rows(renamed.storedKeyLayers(for: "Work"))
        )
        // The rename undone, the second key is on the page again.
        model.takeTheirs(.spaces(.spaceList))
        #expect(rows(model.config.layers) == had)
    }
}
