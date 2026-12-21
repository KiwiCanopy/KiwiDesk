import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A floating or sticky window's KiwiHub row carries the on-window
/// mark's glyph before its Space, and VoiceOver hears the state
/// instead (#3769 item 6).
@Suite("KiwiHub row state mark (#3769)")
@MainActor
struct JumpRowMarkTests {
    private func entry(
        floating: Bool = false,
        sticky: StickyScope = .none,
        status: JumpEntry.Status = .shown,
        target: JumpEntry.Target = .window(WindowID(4))
    ) -> JumpEntry {
        JumpEntry(
            target: target,
            pid: 40,
            app: "Notes",
            title: "List",
            space: "2",
            spaceIcon: nil,
            status: status,
            isFloating: floating,
            sticky: sticky
        )
    }

    @Test("sticky wins, the flag alone floats, the pocket has none")
    func markRule() {
        LocalizationManager.shared.select("en")
        #expect(JumpRowMark.of(entry()) == nil)
        #expect(
            JumpRowMark.of(entry(floating: true))?.symbol
                == FloatingStyle.symbolName
        )
        #expect(
            JumpRowMark.of(entry(floating: true, sticky: .global))?.symbol
                == StickyStyle.symbolName
        )
        #expect(
            JumpRowMark.of(entry(sticky: .display))?.symbol
                == StickyStyle.displaySymbolName
        )
        #expect(
            JumpRowMark.of(entry(floating: true, status: .pocketed)) == nil
        )
        #expect(
            JumpRowMark.of(entry(floating: true, target: .hiddenApp(40)))
                == nil
        )
    }

    @Test("VoiceOver hears the state before the place")
    func spoken() {
        LocalizationManager.shared.select("en")
        let plain = JumpRowText.spoken(entry())
        let floating = JumpRowText.spoken(entry(floating: true))
        let sticky = JumpRowText.spoken(entry(sticky: .global))
        #expect(
            floating
                == plain.replacingOccurrences(
                    of: "List, ",
                    with: "List, Floating, "
                )
        )
        #expect(sticky.contains("List, Sticky, "))
    }

    /// The glyph draws on a window row and the greyed current row,
    /// hidden from VoiceOver, outside the column ⇧ and ⌥ rewrite.
    @Test("the rows draw the glyph beside their trailing column")
    func wiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Jump")
        func squash(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            )
            .split(whereSeparator: \.isWhitespace).joined()
        }
        #expect(
            try squash("JumpRowView.swift").contains(
                "HStack(spacing:8){JumpRowMarkGlyph(entry:drawn.match.entry)"
                    + "trailing}"
            )
        )
        #expect(
            try squash("JumpStripView.swift").contains(
                "HStack(spacing:8){JumpRowMarkGlyph(entry:entry)"
                    + "Text(JumpStripText.yoursTag(entry))}"
            )
        )
        // Core hands the window's own flag and scope over.
        let core = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDeskCore/App/KiwiCore+JumpList.swift"
                )
        )
        .split(whereSeparator: \.isWhitespace).joined()
        #expect(
            core.contains(
                "isFloating:window.isFloating,sticky:window.stickyScope"
            )
        )
        #expect(
            try squash("JumpRowMark.swift").contains(
                ".imageScale(.small).accessibilityHidden(true)"
            )
        )
    }
}
