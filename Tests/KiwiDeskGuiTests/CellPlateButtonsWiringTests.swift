import Foundation
import Testing

/// The cell plate buttons' production wirings no unit test reaches
/// (#3854): each panel's view hands its press to the overlay, the
/// core hears the overlay, each button takes its window action's
/// door, and those doors are the one place the AX presses are
/// called. The behavioural half is `CellPlateButtonsTests`.
@Suite("Cell plate buttons wiring (#3854)", .tags(.census))
struct CellPlateButtonsWiringTests {
    private func flat(
        _ function: String,
        in file: String,
        under dir: String
    ) throws -> String {
        try SourceScan.functionBody(of: function, in: file, under: dir)
            .filter { !$0.isWhitespace }
    }

    @Test("A plate's view hands its buttons to the overlay")
    func viewIsWired() throws {
        let make = try flat(
            "make",
            in: "CellPlateOverlay.swift",
            under: "Borders"
        )
        #expect(
            make.contains(
                "view.onButton={[weakself]in"
                    + "self?.onButton(spec.window,$0)}"
            )
        )
    }

    @Test("The core presses through the window actions' doors")
    func coreIsWired() throws {
        let wiring = try flat(
            "wireCellPlates",
            in: "KiwiCore+CellPlates.swift",
            under: "App"
        )
        #expect(
            wiring.contains(
                "plateOverlay.onButton={[weakself]id,buttonin"
                    + "self?.pressPlateButton(id,button)}"
            )
        )
        let press = try flat(
            "pressPlateButton",
            in: "KiwiCore+PlateButtons.swift",
            under: "App"
        )
        #expect(press.contains("case.close:pressClose(window)"))
        #expect(press.contains("case.minimize:pressMinimize(window)"))
    }

    /// A second caller of either seam, or of the AX press behind
    /// it, would press without the doors' own-window refusal and
    /// refusal cue.
    @Test("Each AX press seam has one caller")
    func seamsHaveOneCaller() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources")
        var counts: [String: Int] = [:]
        let needles = [
            "windowActions.close", "windowActions.minimize",
            "AXWindowActions.pressClose",
            "AXWindowActions.pressMinimize",
        ]
        let files = try SourceScan.censusSources(under: root)
        #expect(files.count > 100)
        for file in files {
            let text = try SourceScan.strippedSource(at: file)
            for needle in needles {
                counts[needle, default: 0] +=
                    text.components(separatedBy: needle).count - 1
            }
        }
        for needle in needles {
            #expect(counts[needle] == 1, "\(needle): \(counts)")
        }
    }
}
