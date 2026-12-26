import Foundation
import Testing

/// Every trash of a shortcut records its removal through
/// `recordKeyRemoval`, which knows a profile's own further key from
/// the shared one (#4302). A row recording under the action itself
/// would take the shared key from every profile.
@Suite("a shortcut's removal has one door (#4302)", .tags(.census))
struct KeyRemovalDoorTests {
    private static let allowed: [String: String] = [
        "SettingsModel+KeyReach.swift": "the door",
        "SettingsModel+HiddenKeys.swift": "the Save's drop, `.here` only",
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
            if source.contains(/recordRemoval\(\s*\.key\b/) {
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
