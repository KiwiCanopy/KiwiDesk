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
    private typealias Face = SequenceActionRowLabel<EmptyView>

    /// The width the popover hands a row: its padding and the
    /// row's own off `SequenceActionMenu.width`.
    private static let rowWidth =
        SequenceActionMenu.width - 2 * SequenceActionMenu.inset
        - 2 * SequenceActionMenu.rowInset

    private static let titleWidth = Face.titleWidth(
        in: rowWidth,
        glyph: ShortcutGlyphView.rowSide
    )

    private func catalogueLabels() -> [String] {
        let expander = ShortcutsFamilyRows(
            spaces: ["1", "2", "mail"],
            icons: [:],
            desktops: KeybindingCatalog.DesktopOffer(
                desktops: [1, 2],
                boundMoves: Set(
                    KeybindingCatalog.moveToDesktop([1, 2]).map(\.lua)
                )
            ),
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

    /// `label`'s bare text, as SwiftUI draws it: its one-line
    /// width, and the height it needs to show whole in the title's
    /// column. AppKit's bold measures wider than SwiftUI's.
    private func measured(
        _ label: String
    ) throws -> (width: CGFloat, height: CGFloat) {
        let text = Text(Self.bold(label))
        let line = try rendered(text, width: nil, height: nil)
        let whole = try rendered(
            text.fixedSize(horizontal: false, vertical: true),
            width: Self.titleWidth,
            height: nil
        )
        return (line.width, whole.height)
    }

    private func rendered(
        _ view: some View,
        width: CGFloat?,
        height: CGFloat?
    ) throws -> CGSize {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(
            width: width,
            height: height
        )
        return try #require(renderer.nsImage).size
    }

    /// A search match bolds part of a name, so every name is
    /// measured and drawn wholly bold, its widest.
    private static func bold(_ label: String) -> AttributedString {
        var text = AttributedString(label)
        text.inlinePresentationIntent = .stronglyEmphasized
        return text
    }

    /// The row face's rendered height at the row's width, offered
    /// `height`: nil as a scroll offers, or one line's, as the
    /// pinned rows' fixed-height stack may.
    private func renderedHeight(
        _ label: String,
        offered height: CGFloat?
    ) throws -> CGFloat {
        let face = SequenceActionRowLabel(
            title: Self.bold(label),
            picked: true
        ) {
            Color.clear.frame(
                width: ShortcutGlyphView.rowSide,
                height: ShortcutGlyphView.rowSide
            )
        }
        return try rendered(face, width: Self.rowWidth, height: height)
            .height
    }

    @Test("a name wider than the column wraps, never cut")
    func longNamesWrap() throws {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select("en") }
        var checked = 0
        for locale in LocalizationManager.shared.available {
            LocalizationManager.shared.select(locale)
            for label in catalogueLabels() {
                let need = try measured(label)
                guard need.width > Self.titleWidth else { continue }
                checked += 1
                for offer in [nil, ShortcutGlyphView.rowSide] {
                    let height = try renderedHeight(label, offered: offer)
                    #expect(
                        height >= need.height - 2,
                        """
                        \(locale), offered \(offer ?? 0) pt: \
                        "\(label)" drew \(height) pt of \(need.height)
                        """
                    )
                }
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

    /// What would cut a name at a call site or in the list above
    /// the face, which the render of the face alone cannot see.
    /// A fixed row height is review's: the glyph frames spell one.
    private static let cuts = ["lineLimit(", "truncationMode("]

    @Test("catalogue and pinned rows draw the wrapping face")
    func rowsTakeTheFace() throws {
        for function in ["row", "pinned", "list"] {
            let source = try body(of: function)
            #expect(!source.isEmpty)
            for cut in Self.cuts {
                #expect(
                    !source.contains(cut),
                    "\(function) cuts a name with \(cut)"
                )
            }
        }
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
