import KiwiDeskCore
import SwiftUI

extension Color {
    /// Resolves mark tint from hex, or `.primary` for the empty
    /// "Automatic" sentinel (#429): `Color(kiwiHex:)` maps empty to
    /// `.clear`, which would preview a configured mark as a hole
    /// (#793).
    static func kiwiMark(_ hex: String) -> Color {
        hex.isEmpty ? .primary : Color(kiwiHex: hex)
    }

    /// Initializes SwiftUI Color from Kiwi hex string
    /// (`HexColor.parse`, #125).
    init(kiwiHex hex: String) {
        guard let c = HexColor.parse(hex) else {
            self = .clear
            return
        }
        self.init(
            red: c.red,
            green: c.green,
            blue: c.blue,
            opacity: c.alpha
        )
    }

    /// Mixes `parts`, each taken opaque, by the share beside it, left
    /// unrounded where `ColorVision.composite` gives 8-bit steps.
    init(kiwiMix parts: [(color: HexColor.RGBA, share: Double)]) {
        var (red, green, blue) = (0.0, 0.0, 0.0)
        for part in parts {
            red += part.color.red * part.share
            green += part.color.green * part.share
            blue += part.color.blue * part.share
        }
        self.init(red: red, green: green, blue: blue)
    }
}
