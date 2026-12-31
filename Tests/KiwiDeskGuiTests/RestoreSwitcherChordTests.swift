import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Restore Defaults keeps KiwiHub on ⌘⇥ (#4096): the last-app row's
/// ⌘⇥ counts as its default, and any other chord on it goes back to
/// ⌥⇥. Counts, discards, greying and the restore across profiles
/// read the one resolved chord.
@Suite("Restore Defaults keeps ⌘⇥ (#4096)", .serialized)
@MainActor
struct RestoreSwitcherChordTests {
    private let commandTab = "command+tab"
    private let optionTab = "option+tab"
    private let own = "KiwiDesk.open_or_focus(\"com.apple.Safari\")"

    /// The seed on a page of one Space, the last-app row on `combo`,
    /// or left out for nil, with `extra` after it.
    private func model(
        _ combo: String?,
        extra: [KeyBinding] = []
    ) -> SettingsModel {
        let model = makeTestModel()
        model.config.spaces = [SpaceID("1")]
        model.config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: [])
        ]
        model.resetShortcutsToDefaults(reach: .here)
        model.config.layers[0].bindings =
            model.config.layers[0].bindings.compactMap {
                guard $0.lua == KiwiHubSide.lastAppLua else { return $0 }
                guard let combo else { return nil }
                var row = $0
                row.combo = combo
                return row
            } + extra
        return model
    }

    private func mine(_ combo: String) -> KeyBinding {
        KeyBinding(combo: combo, lua: own, kind: .application, label: "Safari")
    }

    private func combos(_ model: SettingsModel, _ lua: String) -> [String] {
        model.config.layers[0].bindings.filter { $0.lua == lua }
            .map(\.combo)
    }

    @Test("⌘⇥ alone leaves nothing to restore")
    func commandTabIsADefault() {
        let model = model(commandTab)
        #expect(model.shortcutsTheResetWouldRestore == 0)
        #expect(model.shortcutsTheResetWouldDiscard == 0)
        #expect(!model.hasDefaultsToRestore)
    }

    @Test("a restore for another row keeps ⌘⇥ and counts that row alone")
    func restoreKeepsCommandTab() throws {
        let model = model(commandTab)
        let moved = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.lua == "KiwiDesk.toggle_floating()"
            }
        )
        model.config.layers[0].bindings[moved].combo = "control+option+f12"
        #expect(model.shortcutsTheResetWouldRestore == 1)
        model.resetShortcutsToDefaults(reach: .here)
        #expect(combos(model, KiwiHubSide.lastAppLua) == [commandTab])
        #expect(
            combos(model, "KiwiDesk.toggle_floating()")
                == ["control+option+f"]
        )
        #expect(!model.hasDefaultsToRestore)
    }

    @Test(
        "any other chord, or no row, comes back on ⌥⇥",
        arguments: [
            "hyper+tab", "control+option+y", "command+shift+tab",
            "lcmd+tab", nil,
        ]
    )
    func otherChordsReset(_ combo: String?) {
        let model = model(combo)
        #expect(model.shortcutsTheResetWouldRestore == 1)
        model.resetShortcutsToDefaults(reach: .here)
        #expect(combos(model, KiwiHubSide.lastAppLua) == [optionTab])
    }

    /// With the row beside it on the same chord, ⌘⇥ is in conflict,
    /// and the other action keeps it.
    @Test(
        "another action on ⌘⇥ keeps it and the row takes ⌥⇥",
        arguments: ["command+tab", "option+tab", nil]
    )
    func anotherActionHoldsCommandTab(_ combo: String?) {
        let model = model(combo, extra: [mine(commandTab)])
        #expect(model.shortcutsTheResetWouldDiscard == 0)
        model.resetShortcutsToDefaults(reach: .here)
        #expect(combos(model, KiwiHubSide.lastAppLua) == [optionTab])
        #expect(combos(model, own) == [commandTab])
    }

    @Test("the user's row on ⌥⇥ outlives a restore that keeps ⌘⇥")
    func ownRowOnOptionTab() {
        let kept = model(commandTab, extra: [mine(optionTab)])
        #expect(kept.shortcutsTheResetWouldDiscard == 0)
        kept.resetShortcutsToDefaults(reach: .here)
        #expect(combos(kept, own) == [optionTab])
        #expect(combos(kept, KiwiHubSide.lastAppLua) == [commandTab])
        // The seed needs the chord again once the row is off ⌘⇥.
        let reset = model("hyper+tab", extra: [mine(optionTab)])
        #expect(reset.shortcutsTheResetWouldDiscard == 1)
        reset.resetShortcutsToDefaults(reach: .here)
        #expect(combos(reset, own) == [])
        #expect(combos(reset, KiwiHubSide.lastAppLua) == [optionTab])
    }

    @Test("the dialog says ⌘⇥ is kept, only where it is")
    func dialogLine() throws {
        #expect(model(commandTab).restoredSwitcherChord == .commandTab)
        #expect(model("hyper+tab").restoredSwitcherChord == .seeded)
        let line = DefaultShortcutsRow.switcherLine(.commandTab)
        #expect(line.hasPrefix("\n\n"))
        #expect(line.contains("KiwiHub"))
        #expect(line.contains("⌘⇥"))
        #expect(DefaultShortcutsRow.switcherLine(.seeded) == "")
        let source = SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/Sections/"
                            + "DefaultShortcutsRow.swift"
                    ),
                encoding: .utf8
            )
        ).filter { !$0.isWhitespace }
        #expect(
            source.contains(
                "Text(resetMessage"
                    + "+Self.switcherLine(model.restoredSwitcherChord)"
                    + "+Self.tenthSpaceLine(model.spaceLosingItsKey)"
                    + "+changedLine)"
            )
        )
    }

    // MARK: - Across profiles

    private func row(_ combo: String) -> KeyBinding {
        var row = DefaultKeybindings.windowSwitcherLastAppRow()
        row.combo = combo
        return row
    }

    /// gui.json holds the seed with the last-app row on `base`; Work
    /// is loaded, and Home and Travel are stored beside it, each on
    /// its own chord where `own` names one.
    private func desk(
        base: String,
        own: [String: String]
    ) throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        let seed = model(base).config.layers[0].bindings
        config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: seed)
        ]
        try core.guiConfigStore.save(config)
        for name in ["Work", "Home", "Travel"] {
            var file = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1")],
                spaceModes: [:],
                settings: TilingSettings()
            )
            if let combo = own[name] {
                file.layers = KeyLayerOverride(
                    layers: [
                        KeyLayer(
                            name: KeyLayer.defaultName,
                            bindings: [row(combo)]
                        )
                    ],
                    removed: [KeyLayer.defaultName: [base]]
                )
            }
            if name == "Work" {
                try core.profiles.save(file)
            } else {
                try core.profiles.write(file)
            }
        }
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func stored(
        _ model: SettingsModel,
        _ name: String
    ) throws -> String? {
        let base = model.core.guiConfigStore.load()?.layers ?? []
        let layers =
            try model.core.profiles.read(name: name).layers?
            .resolved(onto: base) ?? base
        return RuleReachTable<String>.combos(layers)[
            RuleReachTable<String>.keyID(
                layer: KeyLayer.defaultName,
                lua: KiwiHubSide.lastAppLua
            )
        ]
    }

    @Test("profiles that share ⌘⇥ are not asked about")
    func sharedCommandTab() throws {
        let model = try desk(base: commandTab, own: [:])
        #expect(model.shortcutsRestoreChangedElsewhere == [])
        #expect(!model.hasDefaultsToRestore)
    }

    @Test("every profile takes the page's ⌘⇥")
    func everyProfileTakesCommandTab() throws {
        let model = try desk(base: commandTab, own: ["Home": "hyper+tab"])
        #expect(model.shortcutsRestoreChangedElsewhere == ["Home"])
        model.resetShortcutsToDefaults(reach: .everyProfile)
        model.updateActiveProfile()
        for name in ["Work", "Home", "Travel"] {
            #expect(try stored(model, name) == commandTab, "\(name)")
        }
    }

    @Test("here keeps the page's ⌘⇥ and leaves the others")
    func hereLeavesOthers() throws {
        let model = try desk(
            base: optionTab,
            own: ["Work": commandTab, "Home": "hyper+tab"]
        )
        model.resetShortcutsToDefaults(reach: .here)
        model.updateActiveProfile()
        #expect(try stored(model, "Work") == commandTab)
        #expect(try stored(model, "Home") == "hyper+tab")
        #expect(try stored(model, "Travel") == optionTab)
    }

    /// The page's chord alone decides: a ⌘⇥ another profile holds is
    /// a change there while this page is on ⌥⇥.
    @Test("another profile's ⌘⇥ is not the page's")
    func pageChordDecides() throws {
        let model = try desk(base: optionTab, own: ["Home": commandTab])
        #expect(model.shortcutsRestoreChangedElsewhere == ["Home"])
        model.resetShortcutsToDefaults(reach: .everyProfile)
        model.updateActiveProfile()
        #expect(try stored(model, "Home") == optionTab)
    }
}
