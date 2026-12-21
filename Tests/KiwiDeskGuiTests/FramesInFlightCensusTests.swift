import Foundation
import Testing

/// Every frame-queue dispatch joins the in-flight count (#4139): a
/// dispatch outside it lets the settle probe read past a write the
/// app has not yet performed, and learn a bound it never had. The
/// EUI toggle's block writes no frame and stays out.
@Suite("Frame dispatches join the in-flight count", .tags(.census))
struct FramesInFlightCensusTests {
    private static let exempt: Set<String> = ["FrameApplier+Queues.swift"]

    @Test("Each frame-queue dispatch begins and ends a count")
    func everyDispatchIsCounted() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/Tiling")
        let files = try FileManager.default
            .contentsOfDirectory(atPath: root.path)
            .filter { $0.hasPrefix("FrameApplier") && $0.hasSuffix(".swift") }
            .filter { !Self.exempt.contains($0) }
        var dispatches = 0
        for file in files {
            let source = try String(
                contentsOf: root.appendingPathComponent(file),
                encoding: .utf8
            )
            let text = SourceScan.stripComments(source)
            func count(_ needle: String) -> Int {
                text.components(separatedBy: needle).count - 1
            }
            let sent = count("queue(for: pid)")
            dispatches += sent
            #expect(count("inFlight.begin(id)") == sent, "\(file)")
            #expect(
                count("defer { inFlight.end(id) }") == sent,
                "\(file)"
            )
        }
        #expect(dispatches >= 4)
    }
}
