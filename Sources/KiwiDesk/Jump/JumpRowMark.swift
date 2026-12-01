import KiwiDeskCore
import SwiftUI

/// A row's state mark (#3769): a floating or sticky window's glyph
/// before its Space, in the row's secondary ink, and the word
/// VoiceOver hears in its place. Its own rule, not the on-window
/// mark's: one glyph, sticky winning where both hold; the float
/// flag alone counts, so a Floating-layout member carries none; none
/// in the pocket or on a hidden app; no mark switch hides it.
struct JumpRowMark: Equatable {
    let symbol: String
    let word: String

    @MainActor
    static func of(_ entry: JumpEntry) -> JumpRowMark? {
        guard !entry.isPocketed, !entry.isHiddenApp else { return nil }
        if let symbol = StickyStyle.symbolName(for: entry.sticky) {
            return JumpRowMark(
                symbol: symbol,
                word: L("jump.status.sticky", "Sticky")
            )
        }
        guard entry.isFloating else { return nil }
        return JumpRowMark(
            symbol: FloatingStyle.symbolName,
            word: L("jump.status.floating", "Floating")
        )
    }
}

/// The mark's glyph, hidden from VoiceOver: the row's label speaks
/// the state.
struct JumpRowMarkGlyph: View {
    let entry: JumpEntry

    var body: some View {
        if let mark = JumpRowMark.of(entry) {
            GlyphImage(mark.symbol)
                .imageScale(.small)
                .accessibilityHidden(true)
        }
    }
}
