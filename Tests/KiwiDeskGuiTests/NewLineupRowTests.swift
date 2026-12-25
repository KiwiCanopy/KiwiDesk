import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The row making a new lineup (#4234): always drawn, greyed where the
/// screens can show none, and still offered to a key sequence there.
@MainActor
@Suite("New lineup shortcut row (#4234)", .serialized)
struct NewLineupRowTests {
    private typealias Fix = LineupFixture

    private let lua = "KiwiDesk.new_lineup()"

    private func expander(_ model: SettingsModel) -> ShortcutsFamilyRows {
        .ofDraft(model, layer: KeyLayer.defaultName)
    }

    private func reference(gap: ShortcutGap?) -> ShortcutsReference {
        ShortcutsReferenceBuilder.build(
            layer: KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "control+option+n",
                        lua: lua,
                        kind: .navigation
                    )
                ]
            ),
            spaces: [],
            spaceIcons: [:],
            desktops: [],
            resizeStep: 50,
            layerNames: [KeyLayer.defaultName],
            newLineupGap: gap
        )
    }

    @Test("drawn with no lineup, last of the lineup rows")
    func alwaysDrawn() throws {
        let rows = expander(Fix.model()).renderedRows(
            for: .shortcuts(.newLineup)
        )
        #expect(rows.map(\.lua) == [lua])
        let order = ShortcutsRowOrder.focusAtRest
        let at = try #require(order.firstIndex(of: .shortcuts(.newLineup)))
        #expect(order[at - 1] == .shortcuts(.showLineup))
        #expect(order[at + 1] == .shortcuts(.spaceHistory))
    }

    @Test("greyed where the screens hold one area")
    func greyedByAreas() {
        LocalizationManager.shared.select("en")
        typealias Refusal = NewLineupRefusal
        #expect(Refusal.over(areas: 2, screens: 1) == nil)
        #expect(Refusal.over(areas: 1, screens: 1) == .oneArea)
        #expect(Refusal.over(areas: 1, screens: 2) == .sameScreens)
        for (split, gap) in [(true, nil), (false, ShortcutGap.oneArea)] {
            let rows = expander(Fix.model(split: split)).rows(
                for: .shortcuts(.newLineup)
            )
            #expect(rows?.map(\.unavailable) == [gap])
        }
        #expect(
            ShortcutGap.oneArea.hint
                == "A lineup needs at least two areas. Connect another "
                + "screen, or split this one in "
                + SettingsDestination.screens.title + "."
        )
    }

    @Test("a sequence keeps the action where one area is connected")
    func pickerKeepsIt() {
        for gap in [nil, ShortcutGap.oneArea, .sameScreens, .noProfile] {
            var rows = expander(Fix.model())
            rows.newLineupGap = gap
            let catalog = SequenceActionCatalog(expander: rows)
            #expect(catalog.command(running: lua)?.unavailable == gap)
        }
        #expect(ShortcutGap.away.hidesFromPickers)
        #expect(ShortcutGap.noMoves.hidesFromPickers)
    }

    /// KiwiHub's groups list only keys that work now.
    @Test("KiwiHub lists its key as unavailable with one area")
    func hubFollowsTheLiveAnswer() {
        LocalizationManager.shared.select("en")
        let works = reference(gap: nil)
        #expect(works.unavailable.isEmpty)
        #expect(
            works.controls.flatMap(\.rows).map(\.label)
                == ["Make a new lineup"]
        )
        let idle = reference(gap: .oneArea)
        #expect(idle.controls.isEmpty)
        #expect(idle.unavailable.map(\.gap) == [.oneArea])
        #expect(ShortcutGap(.oneArea) == .oneArea)
        #expect(ShortcutGap(.sameScreens) == .sameScreens)
        // Nothing is temporary without one, so the key does nothing.
        #expect(ShortcutGap(.noArrangement) == .noProfile)
        #expect(ShortcutGap(.configLoading) == nil)
    }

    /// The reason has a default, so a forgotten call site compiles.
    @Test("KiwiHub hands its live answer in")
    func hubCallSite() throws {
        let source = try String(
            contentsOf: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Jump/"
                        + "JumpPanelController+Shortcuts.swift"
                ),
            encoding: .utf8
        )
        #expect(
            SourceScan.stripComments(source).contains(
                "newLineupGap: ShortcutGap(core.newLineupRefusal)"
            )
        )
    }

    @Test("an imported call files as the row")
    func importClassifies() {
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: "n", lua: lua, kind: .custom)]
            )
        ]
        KeybindingImportClassifier.classify(&config)
        #expect(config.layers[0].bindings.map(\.kind) == [.navigation])
    }
}
