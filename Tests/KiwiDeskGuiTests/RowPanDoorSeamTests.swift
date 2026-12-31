import Foundation
import Testing

/// A held window has no watchdog (#4515), so a hold and its pan start
/// and end together, in `Tiling/RowPan.swift` alone. A second site
/// that ends half of the pair leaves windows held for good, and
/// `onAllAnimationsEnded` silent on every screen.
@Suite("Row pan doors (#4515)", .tags(.census))
struct RowPanDoorSeamTests {
    @Test("one file starts and ends a pan, its hold with it")
    func oneHome() throws {
        let core = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        for (needle, count) in [
            (#"\b(rowPan)\s*=[^=]"#, 2), (#"\banimation\s*\.\s*(hold)\("#, 1),
            (#"\banimation\s*\.\s*(letGo)\("#, 1),
        ] {
            var found: [String: Int] = [:]
            for file in try SourceScan.censusSources(under: core) {
                let hits = SourceScan.allMatches(
                    in: try SourceScan.strippedSource(at: file),
                    pattern: needle
                ).count
                if hits > 0 { found[file.lastPathComponent] = hits }
            }
            #expect(
                found == ["RowPan.swift": count],
                Comment(rawValue: needle)
            )
        }
    }
}
