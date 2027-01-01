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
        case lineup, otherDeleted, otherGone, base, baseOtherDeleted
        case baseOtherGone

        /// Whether the whole-layers way back takes the edit with it.
        var isOfLayers: Bool {
            switch self {
            case .layer, .layerSwap, .otherDeleted, .otherGone: true
            case .base, .baseOtherDeleted, .baseOtherGone: true
            default: false
            }
        }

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
            case .otherGone: model.deleteLayer("Other", .everywhere)
            case .base: model.setShortcutBase(.hyper)
            case .baseOtherDeleted:
                model.setShortcutBase(.hyper)
                model.deleteLayer("Other", .here)
            case .baseOtherGone:
                model.setShortcutBase(.hyper)
                model.deleteLayer("Other", .everywhere)
            }
        }
    }

    let tap = GestureKey(.tap5)
    let held = GestureKey(.tap4, [.control, .option])
    let hyper = GestureKey(.tap4, [.hyper])
    let left = "KiwiDesk.focus(\"left\")"
    let coding = KeyLayerEdits.switchLua("Coding")

    func row(_ key: String, _ lua: String) -> KeyBinding {
        KeyBinding(combo: "ctrl+alt+\(key)", lua: lua, kind: .navigation)
    }

    func space(_ name: String) -> String {
        "KiwiDesk.focus_space(\"\(name)\")"
    }

    func makeModel() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    row("c", KeyLayerEdits.switchLua("Coding")),
                    row("o", KeyLayerEdits.switchLua("Other")),
                    row("s", space("1")),
                    KeyBinding.sequence(
                        combo: "ctrl+alt+k",
                        label: "More",
                        steps: [
                            KeyBinding(combo: "c", lua: coding),
                            KeyBinding(combo: "l", lua: left),
                            KeyBinding(
                                combo: "w",
                                lua: KeybindingCatalog.toggleLens("Writing")
                                    .lua
                            ),
                            KeyBinding.sequence(
                                combo: "m",
                                label: "Move",
                                steps: [
                                    KeyBinding(combo: "c", lua: coding),
                                    KeyBinding(combo: "l", lua: left),
                                ]
                            ),
                            KeyBinding.sequence(
                                combo: "n",
                                label: "No switch",
                                steps: [KeyBinding(combo: "l", lua: left)]
                            ),
                        ]
                    ),
                ]
            ),
            // The switch has the chord `⌃⌥O` would take on `✦`.
            KeyLayer(
                name: "Coding",
                bindings: [
                    KeyBinding(
                        combo: "hyper+o",
                        lua: KeyLayerEdits.switchLua("Other"),
                        kind: .navigation
                    ),
                    row("o", left),
                    row("t", KeyLayerEdits.switchLua("Third")),
                    row("w", KeybindingCatalog.toggleLens("Writing").lua),
                    row("1", space("1")),
                    row("g", space("Old")),
                    // A lineup that is gone; a rename takes its name.
                    row("f", LineupLuaArg.focus("Office")),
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
                held: run(left),
                hyper: run(KeyLayerEdits.switchLua("Other")),
                // The user's own on `✦`, which no switch put there.
                GestureKey(.tap5, [.hyper]): run(left),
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

    /// A base switch respells a chord it moves, which says nothing.
    func rows(_ layers: [KeyLayer]) -> [String] {
        layers.flatMap { layer in
            [layer.name]
                + layer.bindings.map {
                    var row = $0
                    let combo = KeyCombo.parse(row.combo)?.comboString()
                    row.combo = combo ?? row.combo
                    return "  " + row.shortcutShape
                }.sorted()
        }
    }

    /// The page, then what a Save gives the shared rows and each profile.
    func state(_ model: SettingsModel) throws -> [[String]] {
        let files = try #require(model.encodedReach)
        return [
            rows(model.config.layers),
            rows(files.keyBase),
            rows(files.keyLayers(for: "Work")),
            rows(files.keyLayers(for: "Home")),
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

    /// The layers' own edits go with them; every other one stays.
    @Test(
        "the layers put back whole keep the draft's other names",
        arguments: Edit.allCases
    )
    func wholeLayersKeepTheNames(edit: Edit) throws {
        let kept = try makeModel()
        if !edit.isOfLayers { edit.apply(kept) }
        let model = try makeModel()
        edit.apply(model)
        model.deleteLayer("Coding", .here)
        model.takeTheirs(.shortcuts(.layers))
        #expect(try state(model) == state(kept))
        #expect(model.config.gesture == kept.config.gesture)
    }

    @Test("the second key a rename took off a deleted layer is recorded")
    func wholeLayersRecordTheSecondKey() throws {
        let model = try makeModel()
        model.renameSpace(from: "1", to: "Old")
        model.deleteLayer("Coding", .here)
        model.takeTheirs(.shortcuts(.layers))
        model.takeTheirs(.spaces(.spaceList))
        #expect(try state(model) == state(makeModel()))
    }

    @Test("a lens's ↺ finds its rows in a renamed layer")
    func lensRevertInRenamedLayer() throws {
        let kept = try makeModel()
        kept.renameLayer("Coding", to: "Code")
        let model = try makeModel()
        model.renameLayer("Coding", to: "Code")
        model.deleteLens("Writing")
        // The toggle takes its chord back from the row that has it now.
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Code" }
        )
        let one = try #require(
            model.config.layers[at].bindings.firstIndex {
                $0.lua == space("1")
            }
        )
        model.config.layers[at].bindings[one].combo = "ctrl+alt+w"
        model.revertLens(stored: "Writing", page: nil)
        #expect(try state(model) == state(kept))
    }

    /// The switch takes its chord back, and the row that had it returns
    /// to its own under the Space's new name.
    @Test("a row that took the switch's chord keeps its new name")
    func companionKeepsTheName() throws {
        let kept = try makeModel()
        kept.renameSpace(from: "1", to: "Web")
        let model = try makeModel()
        model.renameSpace(from: "1", to: "Web")
        model.deleteLayer("Coding", .here)
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.lua == space("Web")
            }
        )
        model.config.layers[0].bindings[at].combo = "ctrl+alt+c"
        model.revertLayer(stored: "Coding", page: nil)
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
        let one = try #require(
            model.config.layers[at].bindings.firstIndex {
                $0.lua == space("1")
            }
        )
        model.config.layers[at].bindings[one].combo = "hyper+o"
        model.config.layers[at].bindings[0].combo = "ctrl+alt+1"
        model.revertBinding(layer: "Coding", lua: space("1"))
        #expect(try state(model) == state(kept))
    }
}

extension RuleReachSnapshot {
    /// The layers `profile` has once the page is encoded, which
    /// `storedKeyLayers` does not read.
    fileprivate func keyLayers(for profile: String) -> [KeyLayer] {
        keyOverride(for: profile)?.resolved(onto: keyBase) ?? keyBase
    }
}
