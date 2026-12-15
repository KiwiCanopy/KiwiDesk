import SwiftUI

extension SettingsTheme {
    /// An update alert's plain button at rest (#3937): between the
    /// chip's hover and press, since it has no edge and `chipRest`
    /// alone is lost on the white card.
    static let alertButton = token(
        light: 0x12_25_1A,
        dark: 0xE6_EC_E6,
        lightAlpha: 0.13,
        darkAlpha: 0.19
    )
}
