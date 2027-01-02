import Foundation
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// A Space's own gaps row (#1775): its readings, its wiring and its
/// place in the overrides box.
@MainActor
@Suite("Per-Space gaps override row (#1775)")
struct OverrideGapsRowTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let dir =
        "Sources/KiwiDesk/Settings/Components/SpaceOverrides/"

    private func mixedGaps() -> GapSetting {
        var gaps = GapSetting.uniform(10)
        gaps.outer.left = 4
        gaps.inner.vertical = 6
        return gaps
    }

    private static func squashed(_ text: String) -> String {
        text.filter { !$0.isWhitespace }
    }

    private static func source(_ file: String) throws -> String {
        squashed(
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(dir + file)
            )
        )
    }

    @Test("a master reads mixed only while its edges differ")
    func readingsTrackTheEdges() {
        LocalizationManager.shared.select("en")
        for group in GapGroup.allCases {
            #expect(!GapSetting.uniform(10).differs(group))
            #expect(mixedGaps().differs(group))
            // One value while it follows, whatever stands beneath.
            var following = mixedGaps()
            following.border = .init(outer: true, inner: true)
            #expect(!following.differs(group))
        }
        #expect(GapsMasterRow.readout(10, mixed: false) == "10 pt")
    }

    @Test("the inheriting row names both masters")
    func summaryNamesBoth() {
        LocalizationManager.shared.select("en")
        var gaps = GapSetting.uniform(8)
        gaps.outer.top = 2
        #expect(
            OverrideGapsRow.summary(gaps, style: BorderStyle())
                == "outer mixed, inner 8 pt"
        )
        // Following the border reads what the Space gets.
        gaps.border.outer = true
        #expect(
            OverrideGapsRow.summary(gaps, style: BorderStyle())
                == "outer 5 pt, inner 8 pt"
        )
    }

    @Test("checking the row copies the global gaps exactly")
    func checkingPrefillsFromGlobal() {
        var stored: GapSetting? = nil
        let binding = Binding(get: { stored }, set: { stored = $0 })
        overrideToggle(binding, global: mixedGaps()).wrappedValue = true
        #expect(stored == mixedGaps())
        overrideToggle(binding, global: mixedGaps()).wrappedValue = false
        #expect(stored == nil)
    }

    @Test("a floating Space greys the row, a tiling one does not")
    func floatingIsInert() {
        let space = SpaceID("2")
        let key = SettingKey.gaps(.perSpaceOverride)
        let floating = SpacesGates(
            settings: TilingSettings(),
            space: space,
            mode: .floating
        )
        #expect(floating.inertReason(for: key) == .floatingPlacesNone)
        for mode in LayoutMode.allCases where mode != .floating {
            let gates = SpacesGates(
                settings: TilingSettings(),
                space: space,
                mode: mode
            )
            #expect(gates.inertReason(for: key) == nil)
        }
    }

    /// One master row and one comparison for every `Gaps` editor
    /// (gui-census.md ▸ the gap masters, #1383).
    @Test("the gaps row shares the Gaps & Borders masters")
    func gapsRowSharesTheMasters() throws {
        let row = try Self.source("OverrideGapsRow.swift")
        #expect(row.contains("ForEach(GapGroup.allCases,id:\\.self)"))
        #expect(row.contains("GapGroupRows(group:group,"))
        // The border's switch is on another page: one link for both
        // groups, and no anchor of that page's here (#4608).
        #expect(row.contains("besideBorder:false,"))
        #expect(row.contains("ifcaptions,!style.enabled{borderLink}"))
        #expect(
            OverrideGapsRow.borderProse.contains(CrossReferenceRow.linkSlot)
        )
        // The link alone says what the boxes wait on.
        let rows = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/GapsAndBorders/"
                    + "GapGroupRows.swift"
            )
        )
        #expect(
            Self.squashed(rows).contains(
                "returnbesideBorder?GapsBordersGateHelp"
                    + ".needs(for:borderReason):nil"
            )
        )
        // An overridden row still names itself beside its checkbox.
        #expect(row.contains("SettingsRowLabel(label:Self.label,"))
        #expect(!row.contains("SettingsSlider("))
        #expect(row.contains("overrideToggle($value,global:global)"))
        #expect(
            row.contains(
                "inheritsName:SettingsDestination.gapsAndBorders.title"
            )
        )
    }

    /// The row sits above the layout rows on every mode, writes
    /// the Space's own gaps over the global ones, and greys
    /// through the area's resolver.
    @Test("the box draws the gaps row first through its gate")
    func boxDrawsTheRow() throws {
        let box = try Self.source("SpaceOverrideRows.swift")
        #expect(
            box.contains(
                "captionRowgapsRowminSizeRowgroupRule"
                    + "maximizeRowsgroupRulelayoutGroup"
            )
        )
        #expect(
            box.contains(
                Self.squashed(
                    "OverrideGapsRow(value: "
                        + "$model.config.settings.gapsOverride[space], "
                        + "global: g.gapsGlobal, "
                        + "saved: model.diffBaseline.settings"
                        + ".gapsOverride[space], "
                        + "style: g.borderStyle, "
                        + "captions: reason == nil)"
                )
            )
        )
        #expect(
            box.contains("gates.inertReason(for:.gaps(.perSpaceOverride))")
        )
        // The answer is drawn: the row greyed, its reason beside it.
        #expect(
            box.contains("row.modifier(GreyOut(active:true,help:sentence))")
        )
        #expect(box.contains("Text(sentence)"))
        // A remote reason draws its live link instead (#3123).
        #expect(
            box.contains(
                Self.squashed(
                    "if SpacesGateHelp.crossReference(for: reason) "
                        + "!= nil { "
                        + "remoteGateReference(for: "
                        + ".gaps(.perSpaceOverride))"
                )
            )
        )
    }
}
