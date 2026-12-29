import AppKit
import KiwiDeskCore
import SwiftUI

/// Labeled color control with swatch button and hex text field (#68, #231).
struct HexColorField: View {
    let label: String
    /// Accessibility label override for VoiceOver disambiguation (#231).
    var a11yLabel: String?
    /// Label column width.
    var labelWidth: CGFloat = SettingsMetrics.colorLabelColumn
    /// Whether an empty hex represents an "Automatic" adaptive value (#429).
    var automatic: Bool = false
    /// What an Automatic that follows another colour follows
    /// (`ColorPaletteKeys.followers`, #1856); nil for the marks'
    /// adaptive Automatic.
    var follows: ColorFollow?
    /// Offers "No Colour", zero opacity with the hue kept (#2569).
    var clearable = false
    @Binding var hex: String

    var body: some View {
        HStack(spacing: 8) {
            // Wraps rather than cuts, as `SettingsRowLabel` does (#4152).
            Text(label)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: labelWidth, alignment: .leading)
                .dimsWhenDisabled()
            ColorSwatch(
                label: a11yLabel ?? label,
                automatic: automatic,
                follows: follows,
                clearable: clearable,
                hex: $hex
            )
        }
    }

    /// Formats `NSColor` to `#RRGGBB` or `#RRGGBBAA` hex string.
    static func hexString(from color: NSColor) -> String {
        (color.kiwiRGBA ?? HexColor.RGBA(red: 0, green: 0, blue: 0, alpha: 1))
            .hexString()
    }
}

/// The colour an Automatic well follows and the row it is, by
/// that row's own label (#818, #1856).
struct ColorFollow: Equatable {
    let hex: String
    let label: String
}
