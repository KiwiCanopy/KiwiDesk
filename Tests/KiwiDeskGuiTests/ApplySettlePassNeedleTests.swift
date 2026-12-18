import Foundation
import Testing

/// Who arms the pass an explicit apply owes (#2785): `retile`, for
/// the pass it runs, and the body's own re-arm, nowhere else. The
/// arm must read the pass that RUNS, since a held apply is paid by
/// a later plain `retile()` the motion gate merged it into (#804).
/// The behavioural half is `ApplySettlePassTests`.
@Suite("Apply settle pass needle (#2785)", .tags(.census))
struct ApplySettlePassNeedleTests {
    private static let core = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDeskCore")

    @Test("Only retile, the re-arm and the heal stand-down arm the pass")
    func armSitesAreCensused() throws {
        var sites: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: Self.core) {
            let source = Array(
                SourceScan.stripComments(
                    try String(contentsOf: file, encoding: .utf8)
                )
            )
            let calls = SourceScan.callSites(
                in: source,
                for: "oweApplySettlePass"
            ).count
            if calls > 0 { sites[file.lastPathComponent] = calls }
        }
        // The re-arm and the declaration in the pass's own file,
        // and the heal stand-down's grace arm (#2907).
        #expect(
            sites == [
                "KiwiCore+Retile.swift": 1,
                "KiwiCore+ApplySettlePass.swift": 2,
                "KiwiCore+HealStandDown.swift": 1,
            ]
        )
    }

    @Test("retile arms on the pass that runs")
    func armReadsTheRunningPass() throws {
        let retile = try SourceScan.functionBody(
            of: "retile",
            in: "KiwiCore+Retile.swift",
            under: "App"
        )
        // After the gate's verdict, or the arm reads the caller's
        // pass: a held apply arms early and a merged one never.
        let running = try #require(retile.range(of: "let pass = run.pass"))
        let arm = try #require(
            retile.range(of: "if pass.probes { oweApplySettlePass() }")
        )
        #expect(running.lowerBound < arm.lowerBound)
    }
}
