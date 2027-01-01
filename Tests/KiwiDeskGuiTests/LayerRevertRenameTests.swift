import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A deleted layer's ↺ beside another edit of the draft gives the page
/// and the files the edit alone would (#4581). Work is loaded and
/// edited; Home shares everything. Main-actor spend: two test cores and
/// four small file writes per case.
@Suite("Layer revert beside a rename (#4581)", .serialized)
@MainActor
struct LayerRevertRenameTests {
    enum Edit: CaseIterable {
        case none, layer, layerSwap, lens, lensDeleted, space, leftover
        case lineup, otherDeleted

        @MainActor func apply(_ model: SettingsModel) {
            switch self {
            case .none: break
            case .layer: model.renameLayer("Other", to: "Misc")
            case .layerSwap:
                model.renameLayer("Other", to: "Spare")
                model.renameLayer("Third", to: "Other")
                model.renameLayer("Spare", to: "Third")
            case .lens: model.renameLens("Writing", to: "Focus")
            case .lensDeleted: model.deleteLens("Writing")
            case .space: model.renameSpace(from: "1", to: "Web")
            case .leftover: model.renameSpace(from: "1", to: "Old")
            case .lineup: _ = model.renameLineup(from: "Desk", to: "Office")
            case .otherDeleted: model.deleteLayer("Other", .here)
            }
        }
    }

    private let tap = GestureKey(.tap5)
    private let triple = GestureKey(.tap4)

    private func row(_ key: String, _ lua: String) -> KeyBinding {
        KeyBinding(combo: "ctrl+alt+\(key)", lua: lua, kind: .navigation)
    }

    private func space(_ name: String) -> String {
        "KiwiDesk.focus_space(\"\(name)\")"
    }

    private func makeModel() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    row("c", KeyLayerEdits.switchLua("Coding")),
                    row("o", KeyLayerEdits.switchLua("Other")),
                ]
            ),
            KeyLayer(
                name: "Coding",
                bindings: [
                    row("o", KeyLayerEdits.switchLua("Other")),
                    row("t", KeyLayerEdits.switchLua("Third")),
                    row("w", KeybindingCatalog.toggleLens("Writing").lua),
                    row("1", space("1")),
                    row("g", space("Old")),
                    row("d", LineupLuaArg.focus("Desk")),
                ]
            ),
            KeyLayer(name: "Other"), KeyLayer(name: "Third"),
        ]
        func run(_ lua: String) -> KiwiDeskCore.GestureEntry {
            .bound(.run(LuaAction(lua: lua, kind: .navigation)))
        }
        config.gesture = LayerGestures([
            "Coding": GestureMap([
                tap: run(LineupLuaArg.focus("Desk")),
                triple: run(KeyLayerEdits.switchLua("Other")),
            ])
        ])
        try core.guiConfigStore.save(config)
        core.setAppWide(persisting: true) {
            $0.visionLenses = [VisionLens(name: "Writing")]
        }
        let desk = try #require(Lineup(name: "Desk", count: 1, cells: [:]))
        func profile(_ name: String) -> Profile {
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1")],
                spaceModes: [:],
                settings: TilingSettings()
            )
            profile.lineups = [desk]
            return profile
        }
        core.lineups.stored = [desk]
        try core.profiles.save(profile("Work"))
        try core.profiles.write(profile("Home"))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func rows(_ layers: [KeyLayer]) -> [String] {
        layers.flatMap { layer in
            [layer.name] + layer.bindings.map { "  \($0.combo) \($0.lua)" }
        }
    }

    /// The page, then what each profile and the shared rows would store.
    private func state(_ model: SettingsModel) throws -> [[String]] {
        let files = try #require(model.encodedReach)
        return [
            rows(model.config.layers),
            rows(files.storedKeyBase),
            rows(files.storedKeyLayers(for: "Work")),
            rows(files.storedKeyLayers(for: "Home")),
        ]
    }

    @Test(
        "a deleted layer comes back as the draft's other edit leaves it",
        arguments: Edit.allCases,
        [false, true]
    )
    func revertEqualsNoDelete(edit: Edit, editedFirst: Bool) throws {
        let kept = try makeModel()
        edit.apply(kept)
        let model = try makeModel()
        if editedFirst { edit.apply(model) }
        model.deleteLayer("Coding", .here)
        if !editedFirst { edit.apply(model) }
        model.revertLayer(stored: "Coding", page: nil)
        #expect(try state(model) == state(kept))
        #expect(model.config.gesture == kept.config.gesture)
        let (now, want) = (model.encodedReach, kept.encodedReach)
        for name in ["Work", "Home"] {
            #expect(
                now?.gestures.resolved(for: name)
                    == want?.gestures.resolved(for: name)
            )
        }
        #expect(model.reachEdits == kept.reachEdits)
    }

    /// The lens stays renamed: its row is not among the layers'.
    @Test("the layers put back whole keep a renamed lens's name")
    func wholeLayersKeepTheLens() throws {
        let kept = try makeModel()
        kept.renameLens("Writing", to: "Focus")
        let model = try makeModel()
        model.renameLens("Writing", to: "Focus")
        model.deleteLayer("Coding", .here)
        model.takeTheirs(.shortcuts(.layers))
        #expect(try state(model) == state(kept))
    }

    /// The binding's chord went to the switch's row, so both go back.
    @Test("a shortcut's own ↺ leaves a renamed layer's name alone")
    func bindingRevertKeepsTheName() throws {
        let kept = try makeModel()
        kept.renameLayer("Other", to: "Misc")
        let model = try makeModel()
        model.renameLayer("Other", to: "Misc")
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        model.config.layers[at].bindings[3].combo = "ctrl+alt+o"
        model.config.layers[at].bindings[0].combo = "ctrl+alt+1"
        model.revertBinding(layer: "Coding", lua: space("1"))
        #expect(try state(model) == state(kept))
    }
}
