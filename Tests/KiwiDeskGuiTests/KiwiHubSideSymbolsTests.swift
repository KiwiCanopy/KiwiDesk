import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// KiwiHub's side switch draws each side's symbol, never its title,
/// in every language; the title is the tooltip and VoiceOver name,
/// and ⌘ alone rolls the chords in (#4168). `@MainActor` for the
/// renderer, the catalog and the source scan.
@Suite("KiwiHub's side switch draws symbols")
@MainActor
struct KiwiHubSideSymbolsTests {
    private static let symbols = [
        0: ShortcutsReferenceBuilder.sideSymbol(.windows),
        1: ShortcutsReferenceBuilder.sideSymbol(.desktops),
    ]

    private func width(
        titles: [String],
        selected: Int = 0,
        hints: [Int: String] = [:],
        shown: Bool = false
    ) throws -> CGFloat {
        let picker = SegmentedPicker(
            reservesWeight: true,
            hints: hints,
            showsHints: shown,
            symbols: Self.symbols,
            selection: .constant(selected),
            options: titles.enumerated().map { ($1, $0) }
        )
        .fixedSize()
        return try #require(ImageRenderer(content: picker).nsImage)
            .size.width
    }

    /// The width the issue asks to hold: a locale's long titles
    /// cost the switch nothing once symbols draw.
    @Test("a title's length never reaches the switch's width")
    func titlesCostNothing() throws {
        let short = try width(titles: ["W", "D"])
        let long = try width(
            titles: ["Fensterumschalter", "Schreibtischansicht"]
        )
        #expect(long == short)
        let titled = try #require(
            ImageRenderer(
                content: SegmentedPicker(
                    reservesWeight: true,
                    selection: .constant(0),
                    options: [("Fensterumschalter", 0), ("Desktops", 1)]
                ).fixedSize()
            ).nsImage
        ).size.width
        #expect(long < titled)
    }

    @Test("picking a side or holding ⌘ never moves the width")
    func widthHolds() throws {
        let titles = ["Windows", "Desktops"]
        // No chords here: a chord wider than its glyph would hold
        // the width and hide a lost glyph reserve.
        let bare = try width(titles: titles)
        #expect(try width(titles: titles, selected: 1) == bare)
        let hints = [0: "⌃⌥J", 1: "⌃⌥⌘⇧F12"]
        let rest = try width(titles: titles, hints: hints)
        #expect(try width(titles: titles, hints: hints, shown: true) == rest)
    }

    @Test("the tooltip is the title, and its chord where bound")
    func tooltip() {
        LocalizationManager.shared.select("en")
        let help = SegmentedPicker<Int>.symbolHelp(_:hint:)
        #expect(help("Windows", "⌃⌥J") == "Windows (⌃⌥J)")
        #expect(help("Windows", nil) == "Windows")
    }

    @Test("the picker draws the glyph, tips it and keeps it hovered")
    func pickerWiring() throws {
        let source = try SourceScan.segmentedPickerSource(from: #filePath)
            .split(whereSeparator: \.isWhitespace).joined()
        #expect(source.contains("symbol:symbols[option.value],"))
        #expect(
            source.contains(
                "ifletsymbol{symbolFace(symbol,selected:selected)}"
            )
        )
        #expect(
            source.contains(
                ".modifier(SegmentTip(text:symbols[option.value].map{_in"
                    + "Self.symbolHelp(option.title,hint:hints[option.value])"
            )
        )
        // A worded segment takes no `.help` at all.
        #expect(
            source.contains("iflettext{content.help(text)}else{content}")
        )
        #expect(source.components(separatedBy: ".help(").count == 2)
        // The title, never the glyph, stays the VoiceOver name.
        #expect(
            source.contains(
                ".accessibilityLabel(spokenTitles[option.value]??option.title)"
            )
        )
    }

    @Test("the side switch passes every side's symbol")
    func switchWiring() throws {
        let chrome = try String(
            contentsOf: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Jump/JumpPanelChrome.swift"
                ),
            encoding: .utf8
        )
        let squashed = SourceScan.stripComments(chrome)
            .split(whereSeparator: \.isWhitespace).joined()
        // One list of sides feeds both, so a filtered switch (#4166)
        // cannot leave a segment without its glyph.
        #expect(squashed.contains("letsides=JumpScope.allCases"))
        #expect(
            squashed.contains(
                "symbols:Dictionary(uniqueKeysWithValues:sides.map{"
                    + "($0,ShortcutsReferenceBuilder.sideSymbol($0))}"
            )
        )
        #expect(squashed.contains("options:sides.map{($0.title,$0)}"))
    }
}
