import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A shortcut a rename took off the page, through the draft's own doors
/// (#4441, ▸ Ruling); `RenameRecordDroppedTests` has its conditions.
extension SpaceRenameReachTests {
    private static let chordF = "ctrl+alt+f"

    /// Space Five, deleted, left a shortcut that 5 renamed to Five takes
    /// off the page; answers it too.
    private func droppedModel() throws -> (SettingsModel, KeyBinding) {
        let model = try makeModel(
            work: ["1", "5", "Five"],
            home: ["1"],
            beside: [
                KeyBinding(
                    combo: Self.chordF,
                    lua: Self.focus("Five"),
                    kind: .navigation
                )
            ]
        )
        let gone = try #require(
            model.config.layers[0].bindings.first {
                $0.combo == Self.chordF
            }
        )
        model.config.removeSpace("Five")
        #expect(model.renameSpace(from: "5", to: "Five"))
        try #require(model.config.layers[0].bindings.count == 1)
        return (model, gone)
    }

    private func onF(_ model: SettingsModel, _ profile: String) -> [String] {
        (model.encodedReach?.keyLayers.rows(for: profile) ?? [])
            .filter { $0.binding.combo == Self.chordF }
            .map(\.binding.lua)
    }

    @Test("its key given to another action stays that action's")
    func droppedKeyTaken() throws {
        let (model, _) = try droppedModel()
        model.config.layers[0].bindings.append(
            KeyBinding(combo: Self.chordF, lua: "quit()", kind: .custom)
        )
        model.saveAsNewProfile(named: "Copy")
        for name in ["Work", "Copy"] {
            #expect(onF(model, name) == ["quit()"], "\(name)")
        }
        #expect(
            model.config.layers.allSatisfy { layer in
                Set(layer.bindings.map(\.combo)).count
                    == layer.bindings.count
            }
        )
    }

    @Test("put back on the page and removed, it stays removed")
    func droppedBackAndRemoved() throws {
        let (model, gone) = try droppedModel()
        model.config.layers[0].bindings.append(gone)
        model.config.layers[0].bindings.removeAll { $0.id == gone.id }
        _ = model.takeRenamesBack()
        #expect(model.config.layers[0].bindings.map(\.combo) == [Self.chord])
    }

    @Test("Restore Defaults leaves it out")
    func droppedThenRestored() throws {
        let (model, gone) = try droppedModel()
        model.resetShortcutsToDefaults(reach: .here)
        _ = model.takeRenamesBack()
        #expect(
            !model.config.layers[0].bindings.contains { $0.id == gone.id }
        )
    }

    @Test("a Space deleted live takes its dropped shortcut along")
    func droppedOfADeletedSpace() throws {
        let six = KeyBinding(
            combo: "ctrl+alt+6",
            lua: Self.focus("6"),
            kind: .navigation
        )
        let model = try makeModel(work: ["1", "5", "6"], beside: [six])
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.removeSpace("Five")
        #expect(model.renameSpace(from: "6", to: "Five"))
        try #require(model.draftLog.renames.hasDropped)
        model.adoptShortcutDrop(["5", "6"])
        #expect(!model.draftLog.renames.hasDropped)
    }

    /// The page's row of that key is the other Space's.
    @Test("a base switch moves the row a traded name only looks like")
    func baseSwitchAfterASwap() throws {
        let six = KeyBinding(
            combo: "ctrl+alt+6",
            lua: Self.focus("6"),
            kind: .navigation
        )
        let model = try makeModel(
            work: ["1", "5", "6"],
            home: ["1", "5", "6"],
            beside: [six]
        )
        model.core.setAppWide(persisting: false) { $0.hyperKey = .capsLock }
        #expect(model.renameSpace(from: "5", to: "T"))
        #expect(model.renameSpace(from: "6", to: "5"))
        #expect(model.renameSpace(from: "T", to: "6"))
        model.setShortcutBase(.hyper)
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.lua == Self.focus("5")
            }
        )
        model.config.layers[0].bindings[at].combo = Self.chord
        #expect(held(model, "Home")[2] == nil)
        #expect(held(model, "Work")[2] == Self.focus("5"))
    }
}
