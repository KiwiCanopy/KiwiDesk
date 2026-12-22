import Foundation
import Testing

/// A dependent row sits in a `DependentWell`, never under a leading
/// indent (#4152 ▸ Ruling 11). A literal leading padding in Settings
/// is how the retired 20 pt indent was spelled, so every one left is
/// registered here with its count and what it indents instead.
///
/// Scope: `.padding(.leading, <number…>)` and its `[.leading]`
/// spelling, with a literal amount. Not seen, and review's: a
/// named token (`captionIndent`, `shortcutTextIndent`, which name
/// their job), `EdgeInsets`, `.horizontal` and an `.offset(x:)`.
@Suite("Dependent rows take a well, not an indent (#4152)", .tags(.census))
struct DependentIndentScanTests {
    private static let settings = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("Sources/KiwiDesk/Settings")

    /// File → literal leading paddings it may hold. None is a
    /// dependent row.
    static let allowed: [String: Int] = [
        // Under a checkbox: its caption, on the title's edge.
        "LayerReachChecklist.swift": 1,
        "RuleReachChecklist.swift": 1,
        "SpaceBarCard+Rows.swift": 1,
        "LooksShelf+KeepColors.swift": 1,
        // Drawn pictures and chips: geometry, not rows.
        "SpaceAssignmentChip.swift": 1,
        // The footer pill's own inset.
        "SettingsFooter.swift": 1,
        // A sidebar group's heading, on its rows' label edge.
        "SettingsSidebar.swift": 1,
        // Lines listed under their header, not under a parent row.
        "ShortcutBaseRow.swift": 2,
        // Room for the accent stripe that marks a size standing apart.
        "MinWindowSizeRows.swift": 1,
    ]

    private static let pattern =
        #"\.padding\(\s*\[?\s*\.leading\s*\]?\s*,\s*\d"#

    @Test("every literal leading padding is registered")
    func noDependentIndent() throws {
        let regex = try NSRegularExpression(pattern: Self.pattern)
        var found: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: Self.settings) {
            let text = try SourceScan.strippedSource(at: file)
            let range = NSRange(text.startIndex..., in: text)
            let count = regex.numberOfMatches(in: text, range: range)
            if count > 0 { found[file.lastPathComponent] = count }
        }
        // A pattern matching nothing would pass every tree.
        #expect(!found.isEmpty)
        #expect(
            found == Self.allowed,
            """
            A literal leading padding changed: \(found). A row that \
            depends on the row above goes in a DependentWell \
            (#4152 ▸ Ruling 11); anything else joins `allowed` with \
            what it indents.
            """
        )
    }
}
