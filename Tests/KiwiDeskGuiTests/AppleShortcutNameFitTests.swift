import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// The Apple Shortcuts picker shows a user's Shortcut name whole
/// (#3877): a name wider than the row's title column wraps
/// instead of being cut. The names are the user's own, so the
/// fixtures are long ones in several scripts, two sharing their
/// start. Main-actor spend: three 2x renders per fixture.
@Suite("Apple Shortcuts picker names fit (#3877)")
@MainActor
struct AppleShortcutNameFitTests {
    private typealias Face = SequenceActionRowLabel<EmptyView>

    /// The width the popover hands a row: its padding and the
    /// row's own off `AppleShortcutPickerButton.width`.
    private static let rowWidth =
        AppleShortcutPickerButton.width
        - 2 * AppleShortcutPickerButton.inset
        - 2 * AppleShortcutPickerButton.rowInset

    /// The title's column: the row less the check and the stack's
    /// two gaps around the title (no glyph here).
    private static let titleWidth =
        rowWidth - Face.checkWidth - 2 * Face.gap

    private static let names = [
        "Morgenroutine: Fokus einschalten, Musik starten und "
            + "den Kalender öffnen",
        "Morgenroutine: Fokus einschalten, Musik starten und "
            + "die Erinnerungen öffnen",
        "Отправить последний снимок экрана "
            + "в общий чат команды",
        "会議の議事録を作成して"
            + "共有フォルダに保存し、"
            + "参加者全員に通知する",
    ]

    private func rendered(
        _ view: some View,
        width: CGFloat?,
        height: CGFloat? = nil
    ) throws -> CGSize {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(
            width: width,
            height: height
        )
        return try #require(renderer.nsImage).size
    }

    @Test("a name wider than the column wraps, never cut")
    func longNamesWrap() throws {
        var checked = 0
        for name in Self.names {
            let text = Text(name)
            let line = try rendered(text, width: nil)
            guard line.width > Self.titleWidth else { continue }
            checked += 1
            let need = try rendered(
                text.fixedSize(horizontal: false, vertical: true),
                width: Self.titleWidth
            ).height
            // nil as the scroll offers; one line's as a tight stack.
            for offer in [nil, line.height] {
                let face = AppleShortcutPickerButton.label(
                    name,
                    picked: true
                )
                let height = try rendered(
                    face,
                    width: Self.rowWidth,
                    height: offer
                ).height
                #expect(
                    height >= need - 2,
                    """
                    offered \(offer ?? 0) pt: "\(name)" drew \
                    \(height) pt of \(need)
                    """
                )
            }
        }
        #expect(
            checked == Self.names.count,
            "only \(checked) fixtures were wider than the column"
        )
    }

    /// What would cut a name at the call site, which the render of
    /// the face alone cannot see. The walker reads `func`s only, so
    /// a cap on `list`'s stack (a `var`) is review's.
    private static let cuts = ["lineLimit(", "truncationMode("]

    @Test("a row draws the wrapping face")
    func rowTakesTheFace() throws {
        for function in ["row", "label"] {
            let source = try SourceScan.functionBody(
                of: function,
                in: "AppleShortcutPickerButton.swift",
                under: "Settings/Components/Keybindings",
                root: "Sources/KiwiDesk"
            ).filter { !$0.isWhitespace }
            #expect(!source.isEmpty)
            for cut in Self.cuts {
                #expect(
                    !source.contains(cut),
                    "\(function) cuts a name with \(cut)"
                )
            }
            if function == "row" {
                #expect(source.contains("Self.label("))
                #expect(!source.contains("Text("))
            }
            if function == "label" {
                #expect(source.contains("SequenceActionRowLabel("))
            }
        }
    }
}
