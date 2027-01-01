import AppKit

extension NSColor {
    /// Resolves state-mark color or adaptive fallback for empty string (#429).
    static func mark(hex: String, fallback: NSColor) -> NSColor {
        hex.isEmpty ? fallback : NSColor(kiwiHex: hex)
    }

    /// Whether a fill is dark enough to want light ink over it —
    /// the one threshold `contrastingGlyph` and the glass variant
    /// pin share (`GlassTint`, #1308).
    var wantsLightInk: Bool {
        let c = usingColorSpace(.sRGB) ?? self
        let luminance =
            0.299 * c.redComponent
            + 0.587 * c.greenComponent
            + 0.114 * c.blueComponent
        return luminance <= 0.6
    }

    /// Auto-contrasted black or white glyph color for mark fills (#429).
    public var contrastingGlyph: NSColor {
        wantsLightInk ? .white : .black
    }

    /// Opaque sRGB shadow color for focus glow overlays
    /// (`BorderStyle.glowColor(from:)`, #358, #533).
    static func kiwiGlow(hex: String) -> CGColor {
        let base = NSColor(kiwiHex: BorderStyle.glowColor(from: hex))
        let srgb = base.usingColorSpace(.sRGB) ?? base
        return CGColor(
            srgbRed: srgb.redComponent,
            green: srgb.greenComponent,
            blue: srgb.blueComponent,
            alpha: 1
        )
    }

    /// A Fill as the solid path paints it: clear where it has no
    /// colour (`KiwiShelf.hasColour`), never `kiwiHex`'s accent
    /// fallback (#2569).
    convenience init(kiwiFill hex: String) {
        guard KiwiShelf.hasColour(hex) else {
            self.init(srgbRed: 0, green: 0, blue: 0, alpha: 0)
            return
        }
        self.init(kiwiHex: hex)
    }

    /// Its sRGB components, or nil where it has none (a pattern, a
    /// catalog colour no sRGB conversion reaches).
    public var kiwiRGBA: HexColor.RGBA? {
        guard let c = usingColorSpace(.sRGB) else { return nil }
        return HexColor.RGBA(
            red: c.redComponent,
            green: c.greenComponent,
            blue: c.blueComponent,
            alpha: c.alphaComponent
        )
    }

    /// Parses hex color string with fallback to controlAccentColor
    /// (`HexColor.parse`).
    convenience init(kiwiHex hex: String) {
        guard let c = HexColor.parse(hex) else {
            self.init(
                cgColor: NSColor.controlAccentColor.cgColor
            )!
            return
        }
        self.init(
            srgbRed: c.red,
            green: c.green,
            blue: c.blue,
            alpha: c.alpha
        )
    }
}
