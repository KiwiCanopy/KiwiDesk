import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// Every surface that pictures a Desktop, a Space, a screen or
/// layouts reads `ConceptSymbol` (#4019), never a typed name. Scans
/// both source trees.
@Suite("Concept symbols have one copy", .tags(.census))
struct ConceptSymbolTests {
    /// Files that may spell a name, each for its own reason.
    private static let exempt: Set<String> = [
        "ConceptSymbol.swift",
        // The icon picker's choices: a user's own pick.
        "IconCatalog.swift",
        // KiwiDesk's own mark, which shares the layouts' picture.
        "BrandAssets.swift",
    ]

    /// The hand-typed names in `source`. `display` is also a wire
    /// word, so it counts only where a symbol goes.
    static func typedNames(in source: String) -> [String] {
        let distinct = [
            ConceptSymbol.desktop, ConceptSymbol.space,
            ConceptSymbol.screens, ConceptSymbol.layout,
        ].map(NSRegularExpression.escapedPattern).joined(separator: "|")
        let slot =
            "(?i:systemName|systemImage|systemSymbolName|symbol|glyph"
            + "|icon|placeholder|base|badge)"
        return SourceScan.allMatches(
            in: source,
            pattern: "\"(\(distinct))\""
        )
            + SourceScan.allMatches(
                in: source,
                pattern: "\(slot)\\s*[:=(]\\s*"
                    + "(?:[^\"\\n]*\\?\\s*)?\"(\(ConceptSymbol.screen))\""
            )
    }

    @Test("no other file types a concept's symbol")
    func namesAreNotTyped() throws {
        let sources = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources")
        var scanned = 0
        for file in try SourceScan.censusSources(under: sources)
        where !Self.exempt.contains(file.lastPathComponent) {
            scanned += 1
            let typed = Self.typedNames(
                in: try SourceScan.strippedSource(at: file)
            )
            #expect(
                typed.isEmpty,
                "\(file.lastPathComponent) types \(typed)"
            )
        }
        #expect(scanned > 500)
    }

    @Test("a symbol slot counts, a wire word does not")
    func screenNeedsASlot() {
        #expect(
            Self.typedNames(in: #"Image(systemName: "display")"#) == [
                "display"
            ]
        )
        #expect(
            Self.typedNames(in: #"count(n, symbol: "display")"#) == ["display"]
        )
        #expect(Self.typedNames(in: #"case .a: "display.2""#) == ["display.2"])
        #expect(Self.typedNames(in: #"["display": .number(1)]"#).isEmpty)
        #expect(Self.typedNames(in: #".text("display")"#).isEmpty)
    }

    @Test("every name is a real symbol")
    func namesExist() {
        for name in [
            ConceptSymbol.desktop, ConceptSymbol.space, ConceptSymbol.screen,
            ConceptSymbol.screens, ConceptSymbol.layout,
        ] {
            #expect(
                NSImage(systemSymbolName: name, accessibilityDescription: nil)
                    != nil,
                "\(name)"
            )
        }
    }
}
