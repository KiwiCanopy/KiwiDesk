import Foundation
import Testing

/// The #3876 wirings no behaviour suite reaches: the live AX read
/// behind `SheetFocus.readParent` (a fixture element answers no
/// role), the untracked focus report handing its element to the
/// classification that reads it, and the close press marking the
/// plate before the off-main press, which the test seam's
/// synchronous answer cannot tell from a mark in its handler. The
/// behavioural halves are `SheetFocusSignalTests`,
/// `PlateSheetOpenTests` and `PlateSheetMarkTests`.
@Suite("Sheet focus wiring (#3876)")
struct SheetFocusWiringTests {
    private func flat(
        _ function: String,
        in file: String,
        under dir: String
    ) throws -> String {
        try SourceScan.functionBody(of: function, in: file, under: dir)
            .filter { !$0.isWhitespace }
    }

    @Test("The live read asks the role, then the parent")
    func liveReadIsTheSheetsParent() throws {
        let body = try flat(
            "liveParent",
            in: "EventLoop+SheetFocus.swift",
            under: "Events"
        )
        #expect(
            body.contains(
                "guardAXHelper.role(of:element)==kAXSheetRoleelse"
            )
        )
        #expect(body.contains("kAXParentAttribute"))
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDeskCore/Events/"
                        + "EventLoop+SheetFocus.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            source.contains(
                "varreadParent:@MainActor(AXUIElement)->AXUIElement?"
                    + "={SheetFocus.liveParent(of:$0)}"
            )
        )
    }

    @Test("The focus report hands its element to the classifier")
    func focusReportCarriesTheElement() throws {
        let body = try flat(
            "settleFocusReport",
            in: "EventLoop+FocusReport.swift",
            under: "Events"
        )
        #expect(body.contains("element:element,channel:\"focus\""))
    }

    @Test("The close press marks the plate before it presses")
    func closeMarksBeforeThePress() throws {
        let press = try flat(
            "pressButton",
            in: "KiwiCore+WindowActions.swift",
            under: "Commands"
        )
        #expect(press.contains("pressing()press(element){"))
        #expect(press.contains("guard!pressed,letselfelse{return}refused()"))
        // The core's door, not the off-main seam of the same name.
        let close = try SourceScan.functionBody(
            of: "pressClose",
            labeled: "_ window: ManagedWindow",
            in: "KiwiCore+WindowActions.swift",
            under: "Commands"
        ).filter { !$0.isWhitespace }
        #expect(close.contains("pressing:{markPlateClose(window.id)}"))
        #expect(close.contains("self?.tiler.dropPlateClose(window.id)"))
    }
}
