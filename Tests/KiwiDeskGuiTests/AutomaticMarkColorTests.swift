import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// An empty mark colour is Automatic, on the colours that offer it
/// and no other.
@Suite("Automatic mark colour")
@MainActor
struct AutomaticMarkColorTests {
    /// The Automatic sentinel. An EMPTY mark colour means the
    /// adaptive label colour, not "no colour" — `Color(kiwiHex:)`
    /// maps an unparseable hex to `.clear`, which drew the sticky
    /// and floating marks as holes at their shipped defaults.
    @Test("an empty mark colour is Automatic, not clear")
    func automaticIsNotClear() {
        #expect(Color.kiwiMark("") == Color.primary)
        #expect(Color.kiwiMark("#FF0000") != Color.primary)
        #expect(Color.kiwiMark("") != Color.clear)
        // WHICH paths carry the sentinel, as resolved membership
        // rather than as a restatement of the predicate. The
        // first cut asserted `path.hasSuffix(".color")` over
        // paths already filtered by `allowsAutomatic`, whose
        // definition IS that suffix — true by construction and
        // unable to fail (code review, 2026-08-16).
        let automatic = ColorPaletteKeys.all
            .filter(ColorPaletteKeys.allowsAutomatic)
        #expect(
            Set(automatic)
                == [
                    "sticky.color", "floating.color", "pocket.color",
                    "space_bar.focused_highlight_color",
                    "kiwishelf.handle_color",
                ],
            Comment(
                rawValue:
                    "the adaptive set changed: "
                    + automatic.sorted().joined(separator: ", ")
            )
        )
        // And no ordinary `_color` path was admitted — the other
        // direction, which membership alone would not catch if a
        // third mark ever joined legitimately.
        for path in ColorPaletteKeys.all
        where path.hasSuffix("_color")
            && ColorPaletteKeys.followers[path] == nil
            && !ColorPaletteKeys.adaptive.contains(path)
        {
            #expect(!ColorPaletteKeys.allowsAutomatic(path))
        }
    }
}
