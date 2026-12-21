import Foundation
import Testing

/// Every frame-queue dispatch joins the in-flight count (#4139): a
/// dispatch outside it lets the settle probe read past a write the
/// app has not yet performed, and learn a bound it never had. Only
/// `holdEUI`'s block, which writes no frame, stays out. Pairing is
/// checked per dispatch: its `begin` on the line before, its
/// `defer { … end }` first in the block. Trade: a dispatch written
/// as a stored queue (`let q = queue(for:); q.async`) puts its
/// `begin` two lines up and reds here, a false positive by design.
@Suite("Frame dispatches join the in-flight count", .tags(.census))
struct FramesInFlightCensusTests {
    @Test("Each frame-queue dispatch begins and ends a count")
    func everyDispatchIsCounted() throws {
        let tiling = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/Tiling")
        let files = try SourceScan.censusSources(under: tiling)
            .filter { $0.lastPathComponent.hasPrefix("FrameApplier") }
        let exempt = try SourceScan.functionBody(
            of: "holdEUI",
            in: "FrameApplier+Queues.swift",
            under: "Tiling"
        )
        #expect(exempt.contains("queue(for:"), "holdEUI still dispatches")
        var dispatches = 0
        for file in files {
            var text = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            if file.lastPathComponent == "FrameApplier+Queues.swift" {
                text = text.replacingOccurrences(of: exempt, with: "")
            }
            let lines = text.components(separatedBy: "\n")
            for (i, line) in lines.enumerated()
            where line.contains("queue(for:") {
                dispatches += 1
                let site = "\(file.lastPathComponent):\(i + 1)"
                let before = i > 0 ? lines[i - 1] : ""
                let first = i + 1 < lines.count ? lines[i + 1] : ""
                #expect(before.contains("inFlight.begin(id)"), "\(site)")
                #expect(
                    first.contains("defer { inFlight.end(id) }"),
                    "\(site)"
                )
            }
        }
        #expect(dispatches >= 4)
    }
}
