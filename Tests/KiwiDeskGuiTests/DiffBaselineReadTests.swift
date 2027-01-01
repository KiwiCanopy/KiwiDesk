import Foundation
import Testing

@testable import KiwiDesk

/// The change list and every ↺ read the saved side through
/// `diffBaseline` (#4435): `cleanConfig` has the old Space names, and a
/// row or writer that reads it lists a rename again or brings one back.
@Suite("the diff rows' baseline (#4435)", .tags(.census))
struct DiffBaselineReadTests {
    /// The files that may name `cleanConfig`, by what they do with it.
    private static let allowed = [
        "SettingsDiffRowSource+Live.swift":
            "the live rows, whose two sides are both under stored names",
        "SettingsDiffRowSource+LookFold.swift":
            "hands it to `SettingsDraftDiff.between` with the draft's log",
        "SettingsModel+ShortcutRevert.swift":
            "a whole layer, which `RenameRecord.take` renames and records",
    ]

    /// The rows' and the ↺'s files, told by name.
    private static func isReader(_ name: String) -> Bool {
        name.hasPrefix("SettingsDiffRow") || name.contains("Revert")
    }

    @Test("no row and no ↺ reads the raw baseline")
    func readersTakeTheReplay() throws {
        let files = try SourceScan.censusSources(
            under: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings")
        ).filter { Self.isReader($0.lastPathComponent) }
        var raw: Set<String> = []
        var replayed = 0
        for file in files {
            let source = try SourceScan.strippedSource(at: file)
            // The word alone: `between`'s label is no read.
            if source.replacingOccurrences(of: "cleanConfig:", with: "")
                .contains("cleanConfig")
            {
                raw.insert(file.lastPathComponent)
            }
            if source.contains("diffBaseline") { replayed += 1 }
        }
        #expect(replayed > 2, "the readers moved")
        #expect(raw == Set(Self.allowed.keys))
    }
}
