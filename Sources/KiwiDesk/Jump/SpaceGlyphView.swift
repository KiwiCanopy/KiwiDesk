import KiwiDeskCore
import SwiftUI

/// A Space's own icon beside its name in KiwiHub's lists (#1875,
/// #4460), in the caller's font and ink. VoiceOver hears the name
/// alone.
struct SpaceGlyphView: View {
    let glyph: SpaceGlyph

    var body: some View {
        switch glyph {
        case .symbol(let name):
            Image(systemName: name).accessibilityHidden(true)
        case .text(let text, _):
            Text(text).accessibilityHidden(true)
        }
    }
}

/// The icon in a filled tile, which keeps a bare `1` beside the ID
/// `3` from reading as 13 (#4460). One size for every icon: a longer
/// text shrinks inside it.
struct SpaceIconTile: View {
    let glyph: SpaceGlyph
    /// The row's ink, so the tile stands out on its selection too.
    let ink: AnyShapeStyle

    /// Nonisolated, since `DesktopsGeometry` counts it.
    nonisolated static let side: CGFloat = 18
    private static let inset: CGFloat = 1

    var body: some View {
        SpaceGlyphView(glyph: glyph)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(Self.inset)
            .frame(width: Self.side, height: Self.side)
            .background {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(ink)
                    .opacity(0.2)
            }
    }
}
