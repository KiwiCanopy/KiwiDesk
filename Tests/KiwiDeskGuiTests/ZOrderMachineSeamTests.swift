import Foundation
import Testing

/// The one scan behind the raise sequence's seam: the suites that
/// drive `raiseFloatsAndSticky` through a fake WindowServer hold
/// everything past it (`ShownAreaRaiseSequenceTests`).
@Suite("Z-order machine seam (#3826)")
struct ZOrderMachineSeamTests {
    /// Both test twins replace the machine, so nothing else sees
    /// what a live sequence raises through and reads (#3826).
    @Test("The sequence's machine defaults to the real one")
    func machineDefaultsToTheRealOne() throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/Commands")
            .appendingPathComponent("ZOrderMachine.swift")
        let source = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        for needle in [
            "AXHelper.raiseQuietly(", "AXHelper.onScreenStackingOrder()",
            "!AXHelper.mustRaiseOnMainThread(", "Thread.sleep(",
        ] {
            #expect(source.contains(needle), "\(needle)")
        }
        let core = try String(
            contentsOf: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDeskCore/App/KiwiCore.swift"
                ),
            encoding: .utf8
        )
        #expect(core.contains("var zOrderMachine = ZOrderMachine()"))
    }
}
