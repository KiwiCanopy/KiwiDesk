import Foundation
import Testing

/// Every trash of a shortcut records its removal through
/// `recordKeyRemoval`, which takes the row itself (#4302, #4312). A
/// row recording under its action could take another key of it.
@Suite("a shortcut's removal has one door (#4302)", .tags(.census))
struct KeyRemovalDoorTests {
    private static let allowed: [String: String] = [
        "SettingsModel+KeyReach.swift": "the door",
        "SettingsModel+HiddenKeys.swift": "the Save's drop, `.here` only",
        "SettingsModel+ShortcutRestoreReach.swift":
            "a restore's rows, by the id the page had for each",
    ]

    @Test("no view records a shortcut's removal by its action")
    func oneDoor() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
        var found: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            if source.contains(/recordRemoval\(\s*\.key\b/)
                || source.contains(/removal\[\s*\.key\s*,/)
            {
                found.insert(file.lastPathComponent)
            }
        }
        #expect(found == Set(Self.allowed.keys))
    }

    /// A trash that asked `keyReach` itself would read a further key
    /// as the shared one, and record its answer for that.
    @Test("each trash asks by the row it removes")
    func asksByTheRow() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
        var records: Set<String> = []
        var asks: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let name = file.lastPathComponent
            if source.contains("model.recordKeyRemoval(") {
                records.insert(name)
            }
            if source.contains("model.keyRemovalReach(") {
                asks.insert(name)
            }
        }
        #expect(records.contains("KeybindingNavRow.swift"))
        #expect(records == asks)
    }
}
