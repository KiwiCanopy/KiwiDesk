import Foundation
import Testing

/// Pins that the one door every raise pass is built through, and the
/// verdict both raise paths ask, still read the #2840 filter, or an
/// invisible helper window drains on every step.
@Suite("Float raise visibility seam (#2840)")
struct FloatRaiseVisibilitySeamTests {
    @Test("Every pass raises drawn floats alone")
    func raiseTakesTheFilter() throws {
        let pass = try SourceScan.functionBody(
            of: "floatRaisePass",
            in: "KiwiCore+FloatRaisePasses.swift",
            under: "Commands"
        )
        #expect(pass.contains("floats.filter(floatIsDrawn)"))
    }

    @Test("The verdict reads the watch's bounds seam")
    func verdictReadsTheSeam() throws {
        let verdict = try SourceScan.functionBody(
            of: "floatIsDrawn",
            in: "KiwiCore+ZOrderFloatLayer.swift",
            under: "Commands"
        )
        #expect(verdict.contains("FloatDetection.drawsVisibly("))
        #expect(verdict.contains("windowServer.readWindowBounds(id)"))
    }
}
