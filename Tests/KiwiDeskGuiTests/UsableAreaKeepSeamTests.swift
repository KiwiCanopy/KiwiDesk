import Foundation
import Testing

/// Who keeps the usable areas: an opener that never closes would
/// freeze every screen's answer for the session (#1386).
@Suite("Usable area keep seam", .tags(.census))
struct UsableAreaKeepSeamTests {
    @Test("only the retile keeps them, and it closes as it returns")
    func onlyTheRetileOpens() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var openers: [String: Int] = [:]
        var closes = false
        for url in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            let calls = source.occurrences(of: ".keepUsableAreas(")
            guard calls > 0 else { continue }
            openers[url.lastPathComponent] = calls
            closes = source.contains("defer { closeAreas() }")
        }
        #expect(openers == ["KiwiCore+Retile.swift": 1])
        #expect(closes)
    }
}
