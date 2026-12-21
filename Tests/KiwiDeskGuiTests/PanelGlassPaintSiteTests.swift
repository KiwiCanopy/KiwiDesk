import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// KiwiHub's controls draw through its paint, never a Settings ink
/// (#2569): the scope switch, the footer chips and layer pill, and
/// the rows, chips and tiles, needled on their use sites.
@Suite("KiwiHub controls paint through KiwiHub's paint (#2569)")
@MainActor
struct PanelGlassPaintSiteTests {
    private static let gui = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk")

    private static func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: gui.appendingPathComponent(path)
        )
    }

    /// KiwiHub's scope switch is Settings' segmented picker; its
    /// selection and inks come from the paint, whose untinted
    /// defaults are the picker's own tokens (#2569).
    @Test("The scope switch paints through KiwiHub's paint")
    func scopeSwitchReadsThePaint() throws {
        let picker = try SourceScan.segmentedPickerSource(from: #filePath)
        #expect(picker.contains("@Environment(\\.kiwiHubPaint)"))
        #expect(picker.contains(".fill(paint.selection)"))
        #expect(picker.contains("paint.selectionInk"))
        // The selected chord wears the title's ink (#3172).
        #expect(!picker.contains("paint.selectionInkSecondary"))
        #expect(
            picker.contains(
                "? paint.fill(paint.rowHover) : AnyShapeStyle(.clear)"
            )
        )
        for token in [
            "SettingsTheme.accent)", "SettingsTheme.accentInk",
            "SettingsTheme.chipRest",
        ] {
            #expect(!picker.contains(token), "\(token)")
        }
        let paint = KiwiHubPaint()
        #expect(paint.selection == SettingsTheme.accent)
        #expect(paint.selectionInk == SettingsTheme.accentInk)
        #expect(
            paint.selectionInkSecondary == SettingsTheme.accentInkSecondary
        )
        #expect(paint.rowHover == SettingsTheme.chipRest)
    }

    /// KiwiHub's footer buttons rest on the neutral chip, lift in
    /// the shelf's hover, both faded along the Fill (#2725), and
    /// read the panel's inks; the layer pill
    /// takes the highlight (#2569 ▸ owner).
    @Test("KiwiHub's footer chips and layer pill read the paint")
    func footerReadsThePaint() throws {
        let face = try Self.source("Settings/ChipFace.swift")
            .filter { !$0.isWhitespace }
        #expect(face.contains("@Environment(\\.kiwiHubPaint)"))
        // Both the lift and the rest fade along the Fill (#2725).
        #expect(
            face.contains(
                "ifpaint.tinted,lifted{returnpaint.fill(paint.rowHover)}"
            )
        )
        #expect(face.contains("returnpaint.fill(ButtonChipStyle.fill("))
        #expect(face.contains(".background{shape.fill(fill)}"))
        #expect(face.contains("guardpaint.tintedelse{"))
        #expect(face.contains(".foregroundStyle(ink)"))
        let footer = try Self.source("Jump/JumpPanelView+Footer.swift")
        #expect(
            footer.contains("Capsule().fill(paint.selection")
        )
        #expect(!footer.contains("SettingsTheme.accent"))
    }

    @Test("Rows, chips and tiles paint through KiwiHub's paint")
    func rowsReadThePaint() throws {
        // A tile rings its selection in its unselected inks (#3210).
        for (path, selected, lifted, mark) in [
            (
                "Jump/JumpRowView.swift", "drawn.isSelected",
                "drawn.isLifted", "fill(paint.selection))"
            ),
            (
                "Jump/ViewChip.swift", "isSelected", "isLifted",
                "fill(paint.selection))"
            ),
            (
                "Jump/JumpLayoutTile.swift", "false", "isLifted",
                "strokeBorder(paint.selection,"
            ),
        ] {
            let body = try Self.source(path)
            #expect(body.contains("@Environment(\\.kiwiHubPaint)"), "\(path)")
            #expect(
                body.filter { !$0.isWhitespace }.contains(mark),
                "\(path)"
            )
            // Squashed: the call wraps across lines.
            #expect(
                body.filter { !$0.isWhitespace }.contains(
                    "kiwiHubRowInk(paint,selected:\(selected),"
                        + "lifted:\(lifted))"
                ),
                "\(path)"
            )
            for token in ["SettingsTheme.accent", "SettingsTheme.chip"] {
                #expect(!body.contains(token), "\(path): \(token)")
            }
        }
        // The chrome hands KiwiHub its paint, from the glass as
        // drawn.
        let chrome = try Self.source(
            "Settings/Components/Common/PanelGlass.swift"
        ).filter { !$0.isWhitespace }
        #expect(
            chrome.contains(
                ".environment(\\.kiwiHubPaint,KiwiHubPaint.of(glass,"
                    + "ink:ink,tint:tint,increaseContrast:increased))"
            )
        )
    }
}
