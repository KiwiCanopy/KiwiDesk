import CoreGraphics
import Foundation

/// A Fill with no colour (#2569 ▸ "No Colour"): an empty,
/// unparseable or fully transparent hex is one state. `GlassTint`,
/// the solid paths (`NSColor(kiwiFill:)`) and Settings read it here.
extension KiwiShelf {
    /// Whether `hex` is a colour at all: parseable, above zero alpha.
    public static func hasColour(_ hex: String) -> Bool {
        (HexColor.parse(hex)?.alpha ?? 0) > 0
    }

    /// Whether the Fill has a colour.
    public var hasFill: Bool { Self.hasColour(fillColor) }

    /// `hex` with no colour, its hue kept so raising the opacity
    /// brings it back: Settings' "No Color".
    public static func cleared(_ hex: String) -> String {
        guard let rgba = HexColor.parse(hex) else { return "#00000000" }
        return HexColor.RGBA(
            red: rgba.red,
            green: rgba.green,
            blue: rgba.blue,
            alpha: 0
        ).hexString(alwaysAlpha: true)
    }
}
