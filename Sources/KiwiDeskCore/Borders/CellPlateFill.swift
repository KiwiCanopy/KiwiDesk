import AppKit

/// What a cell plate is drawn on: KiwiShelf's Fill, solid, and the ink
/// that reads on it. The desk's plate and the Space overview's both
/// take it from here (#3808, #4528).
public struct CellPlateFill {
    public let color: NSColor
    /// White on it, else black.
    public let wantsLightInk: Bool

    /// Nil for a Fill of no colour; each caller names what it draws
    /// then.
    @MainActor
    public init?(hex: String) {
        guard KiwiShelf.hasColour(hex) else { return nil }
        self.init(NSColor(kiwiFill: hex))
    }

    init(_ color: NSColor) {
        let solid = color.withAlphaComponent(1)
        self.color = solid
        wantsLightInk = solid.contrastingGlyph == .white
    }

    public var ink: NSColor { wantsLightInk ? .white : .black }
}
