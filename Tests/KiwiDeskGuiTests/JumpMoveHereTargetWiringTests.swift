import Foundation
import Testing

@testable import KiwiDesk

/// KiwiHub hands its list and Move here the area it opened over
/// (#2791, #3572): `JumpMoveHereScreenTests` drives the core doors and
/// stays green on a panel that never passes the screen.
@Suite("KiwiHub Move here target wiring (#2791)", .tags(.census))
struct JumpMoveHereTargetWiringTests {
    private static func squashed(_ file: URL) throws -> String {
        try SourceScan.blankedSource(at: file)
            .split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("the list and the pick read the panel's area")
    func pickPassesThePanelSpace() throws {
        let root = SourceScan.repoRoot(from: #filePath)
        let controller = try Self.squashed(
            root.appendingPathComponent(
                "Sources/KiwiDesk/Jump/JumpPanelController.swift"
            )
        )
        #expect(controller.contains("hubArea=core.jumpArea()"))
        // The panel centres over that area (#3572 ruling 1), and the
        // Layout line reads the same "here".
        #expect(
            controller.contains("hubArea.flatMap(core.visibleFrame(of:))")
        )
        let picker = try Self.squashed(
            root.appendingPathComponent(
                "Sources/KiwiDeskCore/App/KiwiCore+LayoutPicker.swift"
            )
        )
        #expect(picker.contains("moveHereSpace(in:area)"))
        // The Desktops side reads the overview over the same area.
        let desktops = try Self.squashed(
            root.appendingPathComponent(
                "Sources/KiwiDesk/Jump/JumpPanelController+Desktops.swift"
            )
        )
        #expect(
            desktops.contains("core.desktopOverview(on:self.hubArea)")
        )
        #expect(
            controller.contains(
                "hubArea=core.jumpArea()"
                    + "pickerSpace=core.layoutPickerSpace(in:hubArea)"
            )
        )
        #expect(
            controller.occurrences(of: "core.jumpSnapshot(on:hubArea)")
                == 1
        )
        #expect(
            controller.occurrences(
                of: "core.moveHere(entry.target,on:hubArea)"
            ) == 1
        )
        // Swap here's "your window" is the same screen's (#2885).
        #expect(
            controller.occurrences(
                of: "core.swapHere(entry.target,on:hubArea)"
            ) == 1
        )
        // No GUI caller reaches either door without the screen.
        let files = try SourceScan.censusSources(
            under: root.appendingPathComponent("Sources/KiwiDesk")
        )
        #expect(files.count > 50)
        for file in files {
            let source = try Self.squashed(file)
            #expect(
                source.occurrences(of: ".moveHere(")
                    + source.occurrences(of: ".swapHere(")
                    + source.occurrences(of: ".openNewWindow(")
                    == source.occurrences(of: ",on:hubArea)"),
                "\(file.lastPathComponent)"
            )
            #expect(
                source.occurrences(of: ".jumpSnapshot(")
                    == source.occurrences(of: "(on:hubArea)"),
                "\(file.lastPathComponent)"
            )
        }
    }

    /// A followed Desktop move's float is placed from the frame it reports,
    /// after the filing and only for such a move: an app may report its
    /// pre-move frame after macOS carried it, while a plain Jump's
    /// un-minimize keeps its frame (#2770).
    @Test("only a followed move's payment places the float, after the filing")
    func paymentPlacesTheHoppedFloat() throws {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDeskCore/App/JumpState.swift"
            )
        let source = try SourceScan.blankedSource(at: file)
            .split(whereSeparator: \.isWhitespace).joined()
        let pay = try #require(source.range(of: "funcpayMoveHereFocus("))
        let filing = try #require(source.range(of: "funcfileMoveHere("))
        // The payment files before it focuses (#2883).
        let payBody = String(source[pay.upperBound..<filing.lowerBound])
        let files = try #require(payBody.range(of: "fileMoveHere(window,"))
        let focus = try #require(payBody.range(of: "focusWindow(window,"))
        #expect(files.lowerBound < focus.lowerBound)
        let body = String(source[filing.upperBound...])
        let file2 = try #require(body.range(of: "fileMembership(window,"))
        let place = try #require(
            body.range(
                of: "}elseifowed.hopped,reanchorFloat(window,to:owed.space)"
            )
        )
        #expect(file2.lowerBound < place.lowerBound)
        #expect(source.occurrences(of: "reanchorFloat(") == 1)
    }
}
