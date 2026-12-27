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
    /// word, so its wire shapes are left out: a reply's key, a
    /// record's argument, and a gesture's id (`wireFiles`).
    static func typedNames(in source: String) -> [String] {
        let names = [
            ConceptSymbol.desktop, ConceptSymbol.space,
            ConceptSymbol.screen, ConceptSymbol.screens,
            ConceptSymbol.layout,
        ].map(NSRegularExpression.escapedPattern).joined(separator: "|")
        return SourceScan.allMatches(
            in: source,
            pattern: "(?<!\\.text\\()\"(\(names))\""
                + "(?!\\s*:\\s*(?:\\.|\\w+\\.))"
        )
    }

    /// Files whose `"display"` is a gesture's id, and how many.
    private static let wireFiles = [
        "OnboardingGestures.swift": 1,
        "OnboardingGestures+Words.swift": 1,
    ]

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
            let wire = Self.wireFiles[file.lastPathComponent] ?? 0
            #expect(
                typed == Array(repeating: ConceptSymbol.screen, count: wire),
                "\(file.lastPathComponent) types \(typed): use ConceptSymbol"
            )
        }
        #expect(scanned > 500)
    }

    @Test("a typed symbol counts in any shape, a wire word does not")
    func wireWordsAreLeftOut() {
        for typed in [
            #"Image(systemName: "display")"#,
            #"case .screens: return "display""#,
            #"case .display: "display""#,
            #"var symbol: String { "display" }"#,
            #"held ? "display" : other"#,
            "held\n    ? other : \"display\"",
        ] {
            #expect(Self.typedNames(in: typed) == ["display"], "\(typed)")
        }
        #expect(
            Self.typedNames(in: #"case .a: "display.2""#) == ["display.2"]
        )
        for wire in [
            #"["display": .number(1)]"#,
            #""display": site.display.map { $0 }"#,
            #".text("display")"#,
        ] {
            #expect(Self.typedNames(in: wire).isEmpty, "\(wire)")
        }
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
