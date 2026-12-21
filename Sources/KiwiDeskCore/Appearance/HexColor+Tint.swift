import Foundation

/// The derived colours a look's drawn background mixes (#3925), so a
/// pattern stays in its look's own palette. Hex in, hex out, alpha
/// dropped; an unparseable colour comes back as it was.
extension HexColor {
    /// `hex` with its hue turned by `degrees` (positive runs red,
    /// yellow, green, blue) at about its own luma.
    public static func turned(_ hex: String, by degrees: Double) -> String {
        guard let c = parse(hex) else { return hex }
        let out = turned(c.red, c.green, c.blue, by: degrees * .pi / 180)
        return string(out.red, out.green, out.blue)
    }

    /// The same turn on channels of any scale, unrounded and
    /// unclamped: a step lost to a hex shows in a long dark fade.
    public static func turned(
        _ red: Double,
        _ green: Double,
        _ blue: Double,
        by radians: Double
    ) -> (red: Double, green: Double, blue: Double) {
        let cosine = cos(radians)
        let sine = sin(radians)
        // SVG's `hueRotate`: a grey that keeps the luma, the colour's
        // distance from it, and that distance a quarter turn on, by
        // SVG's own rounded coefficients.
        let grey = ColorVision.luma(red, green, blue)
        let ahead = (
            red: -0.213 * red - 0.715 * green + 0.928 * blue,
            green: 0.143 * red + 0.140 * green - 0.283 * blue,
            blue: -0.787 * red + 0.715 * green + 0.072 * blue
        )
        return (
            red: grey + (red - grey) * cosine + ahead.red * sine,
            green: grey + (green - grey) * cosine + ahead.green * sine,
            blue: grey + (blue - grey) * cosine + ahead.blue * sine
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
        RGBA(red: red, green: green, blue: blue, alpha: 1).hexString()
    }
}
