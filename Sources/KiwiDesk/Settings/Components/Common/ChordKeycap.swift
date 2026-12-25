import SwiftUI

/// One key drawn as a keycap, the tour's and Simple's KiwiHub line
/// (#2737): shown, never pressed, so it carries no hover or button
/// trait.
struct ChordKeycap: View {
    let text: String
    /// A sided modifier's side word, drawn small before its glyph.
    var side: String?
    /// A shortcut that does nothing now, in the quiet ink.
    var dimmed = false

    var body: some View {
        HStack(spacing: 3) {
            if let side {
                Text(side)
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(SettingsTheme.ink3)
            }
            Text(text)
        }
        .font(.system(size: 12, weight: .semibold).monospaced())
        .keycapChrome(ink: dimmed ? SettingsTheme.ink3 : SettingsTheme.ink)
    }

    /// The "+" between two caps.
    static var plus: some View {
        Text(verbatim: "+")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(SettingsTheme.ink3)
            .padding(.vertical, 4)
    }
}

extension View {
    /// A keycap's chip: the one shape every `ChordKeycap` and the
    /// tour's gesture cap draw (#3427).
    func keycapChrome(ink: Color = SettingsTheme.ink) -> some View {
        foregroundStyle(ink)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(SettingsTheme.sunken)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(SettingsTheme.ink2.opacity(0.3), lineWidth: 1.2)
            )
            .fixedSize()
    }
}
