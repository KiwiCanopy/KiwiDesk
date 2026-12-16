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

    /// `top` laid over `ground` at `share`, each taken opaque and the
    /// mix left unrounded; `ColorVision.composite` gives 8-bit steps.
    init(kiwiHex top: String, share: Double, over ground: String) {
        guard let t = HexColor.parse(top),
            let g = HexColor.parse(ground)
        else {
            self.init(kiwiHex: ground)
            return
        }
        let part = min(max(share, 0), 1)
        self.init(
            red: g.red + (t.red - g.red) * part,
            green: g.green + (t.green - g.green) * part,
            blue: g.blue + (t.blue - g.blue) * part
        )
    }
}
