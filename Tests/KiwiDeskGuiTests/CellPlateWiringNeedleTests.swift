import Foundation
import Testing

/// The cell plate's production wirings no unit test reaches
/// (#3808): the opener is the Space's focus only while it holds
/// the global focus, the pass a play releases runs past the motion
/// gate, and management's stop drops every plate. The behavioural
/// halves are `CellPlatesTests` and `PlateLedgerTests`.
@Suite("Cell plate wiring needle (#3808)")
struct CellPlateWiringNeedleTests {
    private func flat(
        _ function: String,
        in file: String,
        under dir: String
    ) throws -> String {
        try SourceScan.functionBody(of: function, in: file, under: dir)
            .filter { !$0.isWhitespace }
    }

    @Test("A plate opens only for the global focus")
    func openerIsTheGlobalFocus() throws {
        // Both `layoutInput` overloads open on `state:`; the file
        // holds the one opener write.
        let input = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            input.contains(
                "ifcontext.focused==state.workspaces.lastFocused{"
                    + "context.plateOpener=context.focused}"
            )
        )
    }

    @Test("A play's release runs past the motion gate")
    func releaseIsExempt() throws {
        let wiring = try flat(
            "wireCellPlates",
            in: "KiwiCore+CellPlates.swift",
            under: "App"
        )
        #expect(
            wiring.contains(
                "self.tiler.motionGate.exemptingWatchedPlay{"
                    + "self.retile()}"
            )
        )
    }

    @Test("Stop drops every plate and the ledger")
    func stopClears() throws {
        let stop = try flat(
            "stop",
            in: "KiwiCore+Lifecycle.swift",
            under: "App"
        )
        #expect(stop.contains("plateOverlay.clear()"))
        #expect(stop.contains("tiler.plateLedger=.init()"))
    }
}
