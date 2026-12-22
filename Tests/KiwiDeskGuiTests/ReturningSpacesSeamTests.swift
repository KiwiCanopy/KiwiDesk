import Foundation
import Testing

/// Which Spaces remembered windows will come back to is read
/// through `KiwiCore.returningSpaces` (#4017, V1-8): a raw read of
/// the remembered values counts a closed window, which comes back
/// as a new one, and holds its number for nothing. The needle is
/// the mint's old spelling, `rememberedSpaces.values`: it trades
/// reach for no false positives, so a raw read spelled another
/// way (`for (_, m) in rememberedSpaces`, a `.filter` on the
/// map, as a per-window re-file legitimately does) passes, and
/// is review's (`state-and-layout-away.md`).
@Suite("Returning Spaces seam (#4017)", .tags(.census))
struct ReturningSpacesSeamTests {
    @Test("no Core file reads the remembered Spaces raw")
    func noRawRead() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var reads: [String: Int] = [:]
        var accessor = 0
        for url in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            let hits = source.occurrences(of: "rememberedSpaces.values")
            if hits > 0 { reads[url.lastPathComponent] = hits }
            accessor += source.occurrences(of: "var returningSpaces:")
        }
        #expect(reads.isEmpty)
        #expect(accessor == 1)
    }
}
