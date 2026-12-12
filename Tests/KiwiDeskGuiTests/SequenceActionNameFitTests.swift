import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The action picker shows every catalogue name whole, in every
/// catalog (#3856): a name wider than the picker's title column
/// wraps instead of being cut. Main-actor spend: one catalogue
/// build per locale, and one 2x render per name wider than the
/// column (a few dozen).
@Suite("Action picker names fit (#3856)")
@MainActor
struct SequenceActionNameFitTests {
    /// The width the popover hands a row: its padding and the
    /// row's own off `SequenceActionMenu.width`.
    private static let rowWidth = SequenceActionMenu.width - 2 * 12 - 2 * 4

    /// The title's column: the row less the check, the glyph and
    /// the stack's three gaps around them and the spacer.
    private static let titleWidth =
        rowWidth - 12 - ShortcutGlyphView.rowSide - 3 * 6

    private static let font = NSFont.systemFont(
        ofSize: NSFont.systemFontSize
    )

    private func catalogueLabels() -> [String] {
        let expander = ShortcutsFamilyRows(
            spaces: ["1", "2", "mail"],
            icons: [:],
            desktops: KeybindingCatalog.DesktopOffer(desktops: [1, 2]),
            resizeStep: 42,
            layerNames: [KeyLayer.defaultName, "Mouse"],
            currentLayer: KeyLayer.defaultName,
            lenses: ["Writing"],
            lineups: ["Work"],
            lineupSteps: true
        )
        return SequenceActionCatalog(expander: expander)
            .groups.flatMap(\.commands).map(\.resolvedLabel)
    }

    /// `label` laid out in the title's column: its one-line width
    /// and the height it needs to show whole.
    private func measured(
        _ label: String
    ) -> (width: CGFloat, height: CGFloat) {
        let text = NSAttributedString(
            string: label,
            attributes: [.font: Self.font]
        )
        let wrapped = text.boundingRect(
            with: NSSize(
                width: Self.titleWidth,
                height: .greatestFiniteMagnitude
            ),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        return (text.size().width, wrapped.height)
    }

    /// The row face's rendered height at the row's width.
    private func renderedHeight(_ label: String) throws -> CGFloat {
        let renderer = ImageRenderer(
            content: SequenceActionRowLabel(
                title: AttributedString(label),
                picked: true
            ) {
                Color.clear.frame(
                    width: ShortcutGlyphView.rowSide,
                    height: ShortcutGlyphView.rowSide
                )
            }
            .background(Color.white)
        )
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(
            width: Self.rowWidth,
            height: nil
        )
        return try #require(renderer.nsImage).size.height
    }

    @Test("a name wider than the column wraps, never cut")
    func longNamesWrap() throws {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select("en") }
        var checked = 0
        for locale in LocalizationManager.shared.available {
            LocalizationManager.shared.select(locale)
            for label in catalogueLabels() {
                let need = measured(label)
                guard need.width > Self.titleWidth else { continue }
                checked += 1
                let height = try renderedHeight(label)
                #expect(
                    height >= need.height - 2,
                    """
                    \(locale): "\(label)" drew \(height) pt \
                    of \(need.height) pt
                    """
                )
            }
        }
        // `ru` alone has several names past the column (#3856).
        #expect(checked >= 3, "only \(checked) names were wider")
    }

    private func body(of function: String) throws -> String {
        try SourceScan.functionBody(
            of: function,
            in: "SequenceActionMenu.swift",
            under: "Settings/Components/Keybindings/Sequences",
            root: "Sources/KiwiDesk"
        ).filter { !$0.isWhitespace }
    }

    @Test("catalogue and pinned rows draw the wrapping face")
    func rowsTakeTheFace() throws {
        for function in ["row", "pinned"] {
            let source = try body(of: function)
            #expect(!source.isEmpty)
            #expect(
                source.contains("SequenceActionRowLabel("),
                "\(function) draws no SequenceActionRowLabel"
            )
            #expect(
                !source.contains("Text("),
                "\(function) draws a title beside the face"
            )
        }
    }
}
