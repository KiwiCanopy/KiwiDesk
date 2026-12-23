import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The speed strip fits (#3254 ▸ Ruling amendment 2026-11-13): five
/// speeds outgrow the label column's row in several catalogs, so the
/// row stacks its strip under its label at every band, and the strip
/// at its natural width fits the narrowest card interior in every
/// shipped catalog. It cannot see a padding added beside the two
/// insets read here, nor Simple's own card widths.
///
/// Main-actor spend: one hosted strip per catalog, measured once.
@Suite("Animation speed strip fits (#3254)")
@MainActor
struct AnimationSpeedRowFitTests {
    @Test("the strip fits the narrowest card in every catalog")
    func stripFits() {
        defer { LocalizationManager.shared.select("en") }
        let codes = LocaleCatalog.availableLocales() + ["en"]
        #expect(codes.count >= 11)
        // The shipped column: Russian's strip needs 458 of the goal
        // column's 452, which its page lane owes (#4152).
        let interior =
            SettingsShellWidth.narrowestColumn
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
        for code in codes {
            LocalizationManager.shared.select(code)
            var pick: AnimationPacePreset? = .medium
            // The row's own strip, at the width it draws.
            let strip = AnimationSpeedRow.strip(
                spoken: nil,
                selection: Binding(get: { pick }, set: { pick = $0 })
            )
            let width = NSHostingView(rootView: strip).fittingSize.width
            #expect(width > 200, "\(code) measured nothing")
            #expect(width <= interior, "\(code): \(width) in \(interior)")
        }
    }

    @Test("the Reveal strip fits the narrowest card in every catalog")
    func revealFits() {
        defer { LocalizationManager.shared.select("en") }
        let interior =
            SettingsShellWidth.narrowestColumn
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            var pick = KiwiShelf.RevealStyle.slide
            let strip = KiwiShelfCard.revealStrip(
                selection: Binding(get: { pick }, set: { pick = $0 })
            )
            let width = NSHostingView(rootView: strip).fittingSize.width
            #expect(width > 150, "\(code) measured nothing")
            #expect(width <= interior, "\(code): \(width) in \(interior)")
        }
    }

    @Test("the row stacks its strip")
    func rowStacks() throws {
        let flat = { (path: String) in
            try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(path)
            ).filter { !$0.isWhitespace }
        }
        let row = try flat(
            "Sources/KiwiDesk/Settings/Components/Looks/"
                + "AnimationSpeedRow.swift"
        )
        #expect(
            row.contains(
                "SettingsRowShape(alwaysStacks:true){"
                    + "SettingsRowLabel(label:Self.label,help:Self.help)"
                    + "}control:{Self.strip(spoken:spoken,"
            )
        )
        let reveal = try flat(
            "Sources/KiwiDesk/Settings/Components/Bars/"
                + "KiwiShelfCard+Reveal.swift"
        )
        #expect(
            reveal.contains(
                "SettingsRowShape(alwaysStacks:true){SettingsRowLabel("
                    + "label:Self.revealLabel,help:Self.revealHelp)"
                    + "}control:{Self.revealStrip("
            )
        )
        // Each segment at its own label's width: an equal share fits
        // the strip's sum and still cuts its longest label, which the
        // width checks above cannot see.
        for strip in [row, reveal] {
            #expect(
                strip.contains("SegmentedPicker(spokenLabel:")
                    && strip.contains("reservesWeight:true,selection:")
            )
        }
        let shape = try flat(
            "Sources/KiwiDesk/Settings/Components/Common/"
                + "SettingsRowShape.swift"
        )
        #expect(shape.contains("letstacked=alwaysStacks"))
    }
}
