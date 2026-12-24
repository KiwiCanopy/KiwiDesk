import Foundation
import Testing

@testable import KiwiDesk

/// The jump bar's lines (#1520 amendment 6): each starts at the
/// leading inset, and no caption is drawn over them (#4152). The bar
/// names no layer: the strip above the switcher does (#3535).
@Suite("Shortcuts jump caption")
struct ShortcutsJumpCaptionTests {
    @Test("the row leads, naming no layer and drawing no caption")
    func rowLeads() throws {
        let bar = try Self.source(
            "Components/Keybindings/ShortcutsJumpBar.swift"
        )
        #expect(bar.contains("FlowLayout(spacing:Self.spacing){"))
        #expect(!bar.contains("FlowLayout(spacing:Self.spacing,alignment"))
        #expect(bar.contains(".frame(maxWidth:.infinity,alignment:.leading)"))
        // The chips' titles are the bar's only text.
        #expect(bar.occurrences(of: "Text(") == 1)
        #expect(bar.contains("Text(title)"))
        #expect(!bar.contains("readout"))
        let jump = try Self.source("Sections/ShortcutsSection+Jump.swift")
        #expect(!jump.contains("shortcuts.editing_layer"))
    }

    private static func source(_ path: String) throws -> String {
        SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/\(path)"
                    ),
                encoding: .utf8
            )
        )
        .split(whereSeparator: \.isWhitespace)
        .joined()
    }
}
