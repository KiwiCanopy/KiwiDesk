import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The lineup shortcut rows (#3821): drawn while there is a lineup
/// or a chord to see, named on every surface, and parked under
/// Inactive once their lineup is gone.
@MainActor
@Suite("Shortcuts lineup rows (#3821)", .serialized)
struct ShortcutsLineupRowsTests {
    private typealias Fix = LineupFixture

    private func row(_ lua: String) -> KeyBinding {
        KeyBinding(combo: "control+option+w", lua: lua, kind: .navigation)
    }

    private func luas(_ model: SettingsModel, _ key: ShortcutsKey) -> [String]
    {
        let expander = ShortcutsFamilyRows.ofDraft(
            model,
            layer: KeyLayer.defaultName
        )
        return (expander.rows(for: .shortcuts(key)) ?? []).map(\.lua)
    }

    @Test("no lineup draws no row, unless a step is bound")
    func rowsNeedALineup() {
        let model = Fix.model()
        #expect(luas(model, .lineupStep).isEmpty)
        #expect(luas(model, .showLineup).isEmpty)
        model.config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [row("KiwiDesk.focus_lineup_last()")]
            )
        ]
        #expect(luas(model, .lineupStep).count == 4)
    }

    @Test("a lineup draws its row, with its icon, and the steps")
    func rowsPerLineup() {
        var work = Fix.lineup("Work")
        work.icon = "star"
        let model = Fix.model([work, Fix.lineup("Two", count: 2)])
        #expect(
            luas(model, .lineupStep) == [
                "KiwiDesk.focus_lineup_previous()",
                "KiwiDesk.focus_lineup_next()",
                "KiwiDesk.focus_lineup_last()",
                "KiwiDesk.focus_space_or_lineup_last()",
            ]
        )
        #expect(
            luas(model, .showLineup)
                == ["Work", "Two"].map(LineupLuaArg.focus)
        )
        let rows = ShortcutsFamilyRows.ofDraft(
            model,
            layer: KeyLayer.defaultName
        ).rows(for: .shortcuts(.showLineup))
        #expect(rows?.map(\.icon) == ["star", nil])
    }

    /// #4472: no key, no row, and no default ships one.
    @Test("a move that shows a lineup draws only while it has a key")
    func moveRowsNeedAKey() {
        let lua = "KiwiDesk.move_to_space_and_follow_lineup(\"1\")"
        let model = Fix.model([Fix.lineup("Work")])
        model.config.spaces = ["1", "2"]
        #expect(luas(model, .moveToSpaceLineup).isEmpty)
        model.config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: [row(lua)])
        ]
        #expect(luas(model, .moveToSpaceLineup) == [lua])
        let expander = ShortcutsFamilyRows.ofDraft(
            model,
            layer: KeyLayer.defaultName
        )
        LocalizationManager.shared.select("en")
        #expect(
            expander.rows(for: .shortcuts(.moveToSpaceLineup))?
                .map(\.resolvedLabel) == ["Move to Space 1 & show lineup"]
        )
        // Its Space gone, the key is parked as its siblings are.
        #expect(
            OrphanedShortcuts.commands(bindings: [row(lua)], spaces: ["2"])
                .map(\.lua) == [lua]
        )
    }

    @Test("a deleted lineup's chord is parked under Inactive")
    func deletedLineupIsInactive() {
        let bindings = [
            row(LineupLuaArg.focus("Gone")), row(LineupLuaArg.focus("Work")),
        ]
        let parked = OrphanedShortcuts.commands(
            bindings: bindings,
            spaces: [],
            lineups: ["Work"]
        )
        #expect(parked.map(\.lua) == [LineupLuaArg.focus("Gone")])
        let captions = OrphanedShortcuts.captions(for: parked)
        #expect(captions.lineups && !captions.spaces && !captions.layers)
        // A caller naming no lineups claims none is gone.
        #expect(
            OrphanedShortcuts.commands(bindings: bindings, spaces: [])
                .isEmpty
        )
    }

    /// A `define_lineup` beside a Settings-managed config works, so
    /// its chord is no orphan and Restore Defaults keeps it.
    @Test("a session lineup's chord is live on the live target")
    func sessionLineupIsLive() {
        let model = Fix.model([Fix.lineup("Work")])
        model.core.lineups.define(Fix.lineup("Desk"))
        #expect(model.listedLineups.map(\.name) == ["Work"])
        // A declaration belongs to the config load, not a profile.
        model.target = .storedProfile("Other")
        #expect(model.shortcutLineups.map(\.name) == ["Work", "Desk"])
        model.target = .live
        #expect(model.shortcutLineups.map(\.name) == ["Work", "Desk"])
        #expect(
            luas(model, .showLineup)
                == ["Work", "Desk"].map(LineupLuaArg.focus)
        )
        model.config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    row(LineupLuaArg.focus("Desk")),
                    row(LineupLuaArg.focus("Gone")),
                ]
            )
        ]
        #expect(
            model.orphanLuaInDefaultLayer == [LineupLuaArg.focus("Gone")]
        )
    }

    @Test("an imported lineup call files as its row")
    func importsClassify() {
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    LineupLuaArg.focus("Work"), "KiwiDesk.focus_lineup_next()",
                ].map { KeyBinding(combo: "w", lua: $0, kind: .custom) }
            )
        ]
        KeybindingImportClassifier.classify(&config)
        let filed = config.layers[0].bindings
        #expect(filed.map(\.kind) == [.navigation, .navigation])
        #expect(
            filed.map(\.label)
                == [LineupLuaArg.label("Work"), "Show next lineup"]
        )
    }

    @Test("every lineup step wears the lineup glyph")
    func stepGlyphs() {
        let glyphs = KeybindingCatalog.lineupStepRows.map {
            ShortcutsReferenceBuilder.icon(for: $0)?.symbolName
        }
        #expect(Set(glyphs) == ["rectangle.split.2x2"])
    }

    /// The catalogue's stored label is the one Core's rename door
    /// rewrites, and a lineup named for a Space verb keeps its own
    /// glyph.
    @Test("the row's label, name and glyph are the lineup's")
    func rowIdentity() {
        LocalizationManager.shared.select("en")
        let command = KeybindingCatalog.showLineup("my_space")
        #expect(command.label == LineupLuaArg.label("my_space"))
        #expect(command.resolvedLabel == "Show lineup my_space")
        #expect(
            ShortcutsReferenceBuilder.icon(for: command)?.symbolName
                == "rectangle.split.2x2"
        )
        #expect(
            KeybindingCatalog.localizedName(
                of: row(LineupLuaArg.focus("Gone")),
                config: GuiConfig()
            ) == "Show lineup Gone"
        )
    }

    @Test("the gesture and sequence pickers offer the lineup rows")
    func pickersOfferLineups() {
        let order = ShortcutsRowOrder.focusAtRest
        #expect(order.contains(.shortcuts(.lineupStep)))
        #expect(order.contains(.shortcuts(.showLineup)))
        let model = Fix.model([Fix.lineup("Work")])
        let offered = SequenceActionCatalog(
            expander: .ofDraft(model, layer: KeyLayer.defaultName)
        ).groups.flatMap(\.commands).map(\.lua)
        #expect(offered.contains(LineupLuaArg.focus("Work")))
        #expect(offered.contains("KiwiDesk.focus_lineup_last()"))
        #expect(offered.contains("KiwiDesk.focus_space_or_lineup_last()"))
    }
}
