import Foundation
import Testing

/// `defersEventRetiles` stays a Bool because its two raisers, the
/// boot scan and the startup sweep, never overlap (#4017, V1-13,
/// `architect-reviewer`): `beginScan` refuses a running loop,
/// `beginSweep` needs one, and `finishBoot` lowers it before the
/// sweep is armed. A writer anywhere else could overlap them, and
/// the first lower would end the other's batch; it shows it
/// cannot, or the flag takes named holders. Tests set the flag as
/// a fixture and are out of scope.
@Suite("Event retile deferral writers (#4017)", .tags(.census))
struct EventRetileDeferralCensusTests {
    private static let allowed: [String: Int] = [
        // Raised at start, lowered on a refused scan and at
        // `finishBoot`.
        "KiwiCore+Boot.swift": 3,
        // Raised per sweep pass, lowered and raised around each
        // chunk's retile, lowered at the sweep's end and at stop.
        "KiwiCore+Lifecycle.swift": 5,
        // The declaration.
        "KiwiCore.swift": 1,
    ]

    @Test("only boot and the startup sweep write the flag")
    func writersAreRuled() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var writes: [String: Int] = [:]
        for url in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            let hits = source.occurrences(of: "defersEventRetiles =")
            if hits > 0 { writes[url.lastPathComponent] = hits }
        }
        #expect(writes == Self.allowed)
    }

    /// Who reads the flag, and how often. A door that skips a
    /// retile for it raises `deferredEventRetile` too, or what it
    /// skipped waits for the sweep's end; the other two skip none.
    private static let readers: [String: (reads: Int, owes: Bool)] = [
        "KiwiCore+Events.swift": (2, true),
        "KiwiCore+UnsolicitedResize.swift": (1, true),
        "KiwiCore+MonitorSettle.swift": (1, true),
        // A float's placement and a launch follow, no retile.
        "KiwiCore+DetectedFlip.swift": (1, false),
        "KiwiCore+LaunchFollow.swift": (1, false),
    ]

    @Test("a door that skips a retile owes the chunk one")
    func skippersOweThePass() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var reads: [String: Int] = [:]
        for url in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            let name = url.lastPathComponent
            let hits =
                source.occurrences(of: "defersEventRetiles")
                - source.occurrences(of: "defersEventRetiles =")
            if hits > 0 { reads[name] = hits }
            if Self.readers[name]?.owes == true {
                #expect(
                    source.contains("deferredEventRetile = true"),
                    "\(name)"
                )
            }
        }
        #expect(reads == Self.readers.mapValues(\.reads))
    }
}
