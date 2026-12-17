import Foundation

/// The derived colours a look's drawn background mixes (#3925), so a
/// pattern stays in its look's own palette. Hex in, hex out, alpha
/// dropped; an unparseable colour comes back as it was.
extension HexColor {
    /// `hex` with its hue turned by `degrees` (positive runs red,
    /// yellow, green, blue) at about its own luma.
    public static func turned(_ hex: String, by degrees: Double) -> String {
        guard let c = parse(hex) else { return hex }
        let cosine = cos(degrees * .pi / 180)
        let sine = sin(degrees * .pi / 180)
        // SVG's `hueRotate`: a grey that keeps the luma, the colour's
        // distance from it, and that distance a quarter turn on, by
        // SVG's own rounded coefficients.
        let grey = ColorVision.luma(c.red, c.green, c.blue)
        let ahead = (
            red: -0.213 * c.red - 0.715 * c.green + 0.928 * c.blue,
            green: 0.143 * c.red + 0.140 * c.green - 0.283 * c.blue,
            blue: -0.787 * c.red + 0.715 * c.green + 0.072 * c.blue
        )
        return string(
            grey + (c.red - grey) * cosine + ahead.red * sine,
            grey + (c.green - grey) * cosine + ahead.green * sine,
            grey + (c.blue - grey) * cosine + ahead.blue * sine
        )
    }

    /// `hex` moved by `share` of the way `hue` stands from grey, at
    /// about its own luma.
    public static func tinted(
        _ hex: String,
        toward hue: String,
        _ share: Double
    ) -> String {
        guard let c = parse(hex), let h = parse(hue) else { return hex }
        let grey = ColorVision.luma(h.red, h.green, h.blue)
        return string(
            c.red + share * (h.red - grey),
            c.green + share * (h.green - grey),
            c.blue + share * (h.blue - grey)
        )
    }

    /// How far a colour stands from grey, 0...1 (HSB's saturation).
    public static func saturation(_ hex: String) -> Double? {
        guard let c = parse(hex) else { return nil }
        let top = max(c.red, c.green, c.blue)
        let low = min(c.red, c.green, c.blue)
        return top == 0 ? 0 : (top - low) / top
    }

    /// One channel, 0...1, as its two hex digits.
    static func byte(_ value: Double) -> String {
        String(format: "%02X", Int((min(max(value, 0), 1) * 255).rounded()))
    }

    private static func string(
        _ red: Double,
        _ green: Double,
        _ blue: Double
    ) -> String {
        "#" + [red, green, blue].map(byte).joined()
    }
}
