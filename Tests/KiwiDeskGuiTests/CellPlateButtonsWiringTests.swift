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

    /// A caller beside the two doors, `pressClose` and KiwiHub's
    /// `jumpClose` (#3951), or a press outside the seams, would
    /// press without their own-window refusal and refusal cue.
    @Test("Each AX press seam is called by its doors alone")
    func seamsKeepTheirDoors() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources")
        var counts: [String: Int] = [:]
        let needles = [
            // `pressClose` hands the seam on; `jumpClose` calls it and
            // its three siblings, which the total holds complete.
            "windowActions.close": 5,
            "windowActions.close,": 1,
            "windowActions.close(": 1,
            "windowActions.closeUntracked(": 1,
            "windowActions.closeAway(": 1,
            "windowActions.closeOwn(": 1,
            // The plate's and the verb's door, and the two keys'.
            "windowActions.minimize": 3,
            "windowActions.minimize(": 1,
            "windowActions.minimizeOwn(": 1,
            // One per close seam that presses through AX.
            "AXWindowActions.pressClose": 3,
            "AXWindowActions.pressMinimize": 1,
        ]
        let files = try SourceScan.censusSources(under: root)
        #expect(files.count > 100)
        for file in files {
            let text = try SourceScan.strippedSource(at: file)
            for needle in needles.keys {
                counts[needle, default: 0] +=
                    text.components(separatedBy: needle).count - 1
            }
        }
        for (needle, sites) in needles {
            #expect(counts[needle] == sites, "\(needle): \(counts)")
        }
    }
}
