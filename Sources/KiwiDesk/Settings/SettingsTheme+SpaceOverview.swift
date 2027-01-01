import SwiftUI

/// The Space overview's own colours (#4528). Its names wear the Space
/// Bar's instead.
extension SettingsTheme {
    /// Over the blurred wallpaper, and over what search leaves out.
    static let overviewGround = token(light: 0xF1_F3_ED, dark: 0x12_25_1A)
    /// A Space's outline.
    static let overviewEdge = token(
        light: 0x12_25_1A,
        dark: 0xE6_EC_E6,
        lightAlpha: 0.18,
        darkAlpha: 0.22
    )
    /// The outline under Increase Contrast.
    static let overviewStrongEdge = token(
        light: 0x12_25_1A,
        dark: 0xE6_EC_E6
    )
    /// A window without a picture.
    static let overviewPanel = token(light: 0xFF_FF_FF, dark: 0x1E_34_27)
    /// Tells two panels apart where they overlap.
    static let overviewPanelEdge = token(
        light: 0x12_25_1A,
        dark: 0xE6_EC_E6,
        lightAlpha: 0.50,
        darkAlpha: 0.45
    )
    /// Round the window under the pointer.
    static let overviewHover = token(light: 0x64_72_6A, dark: 0xE6_EC_E6)
    /// Between the ring and its window.
    static let overviewRingGap = token(light: 0xFF_FF_FF, dark: 0x08_12_0C)
}
