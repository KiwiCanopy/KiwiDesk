import SwiftUI

/// A fixed picker row's face: the check column, an optional glyph
/// and the name. A long name wraps rather than truncates, since a
/// name cut short can match its neighbour's (#3856, #3877); the
/// check and glyph sit on the first line.
struct SequenceActionRowLabel<Glyph: View>: View {
    let title: AttributedString
    var picked = false
    @ViewBuilder let glyph: () -> Glyph

    /// The check column's width and the gap between the parts.
    static var checkWidth: CGFloat { 12 }
    static var gap: CGFloat { 6 }

    /// The name's column in a row `width` wide: less the check, the
    /// glyph if any, and the gaps between the stack's parts.
    static func titleWidth(
        in width: CGFloat,
        glyph: CGFloat?
    ) -> CGFloat {
        let glyphRoom = glyph.map { $0 + gap } ?? 0
        return width - checkWidth - glyphRoom - 2 * gap
    }

    var body: some View {
        HStack(alignment: .top, spacing: Self.gap) {
            Image(systemName: "checkmark")
                .font(.caption.weight(.semibold))
                .opacity(picked ? 1 : 0)
                .frame(
                    width: Self.checkWidth,
                    height: ShortcutGlyphView.rowSide
                )
                .accessibilityHidden(true)
            glyph()
            Text(title)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
