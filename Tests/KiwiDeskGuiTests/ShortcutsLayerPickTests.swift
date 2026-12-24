import Foundation
import Testing

@testable import KiwiDesk

/// The picked layer is one value on `nav`, which Shortcuts and
/// Mouse & Trackpad both read (#1127, #4152).
@Suite("Shortcuts layer pick", .tags(.census))
struct ShortcutsLayerPickTests {
    private static let tree = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk")

    private static func squashed(_ file: URL) throws -> String {
        SourceScan.stripComments(
            try String(contentsOf: file, encoding: .utf8)
        )
        .filter { !$0.isWhitespace }
    }

    @Test("the section publishes its selection to the model")
    func sectionWritesTheSelection() throws {
        let section = try Self.squashed(
            Self.tree.appendingPathComponent(
                "Settings/Sections/ShortcutsSection.swift"
            )
        )
        #expect(section.contains("set:{model.pickShortcutsLayer($0)}"))
        #expect(section.contains("model.nav.shortcutsLayerSelection"))
        // Both strip mounts take that binding, not a local one.
        #expect(section.occurrences(of: "selected:selection") == 2)
        #expect(section.occurrences(of: "@Stateprivatevarselected") == 0)
    }

    /// The `??` is the subject, never the raw field, which
    /// `resetSurfaces` and `ensureSelection` write legitimately: a
    /// second reader coalescing inline answers its own default, as
    /// `layoutModeTab`'s two did.
    @Test("the landing is coalesced in exactly one place")
    func oneCoalescingInTheTree() throws {
        var homes: [String] = []
        for file in try SourceScan.censusSources(under: Self.tree) {
            let count = try Self.squashed(file)
                .occurrences(of: "shortcutsLayer??")
            if count > 0 {
                homes.append("\(file.lastPathComponent) x\(count)")
            }
        }
        #expect(homes == ["SettingsNavigation.swift x1"])
    }
}
