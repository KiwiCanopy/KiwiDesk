import CoreGraphics
import KiwiDeskCore

/// The bar cards' slider bands where Core clamps one edge
/// (#1359, gui-conventions.md): that edge is DERIVED from the Core constant,
/// the other is the GUI's curation, Lua open beyond it.
/// `BarSliderBandTests` holds both the derivation and that every
/// consumer reads from here.
enum BarSliderBands {
    /// Both bars' Thickness rows: the Core floor up to 80 pt.
    static let thickness: ClosedRange<Double> =
        Double(KiwiShelf.minThickness)...80

    /// Both bars' margin rows (#1516): the Core floor up to a
    /// curated 60 pt — past the default outer gap by a wide
    /// margin, since the value is extra room.
    static let margin: ClosedRange<Double> =
        Double(KiwiShelf.minMargin)...60

    /// The shelf's Glyph size row (#1713): Core's content floor
    /// up to the draft's thickness — past it `contentDepth` draws
    /// the thickness whatever the value, so the slider has no
    /// stretch that does nothing. Lua is open beyond it.
    static func glyphSize(thickness: CGFloat) -> ClosedRange<Double> {
        let floor = Double(KiwiShelf.minContentDepth)
        return floor...max(Double(thickness), floor + 1)
    }

    /// The shelf's Font size row (#1713): a curated legible floor
    /// up to the draft's thickness, so the size an automatic font
    /// draws always sits inside it. Core clamps neither edge, so
    /// Lua stays open beyond both.
    static func fontSize(thickness: CGFloat) -> ClosedRange<Double> {
        let floor = 6.0
        return floor...max(Double(thickness), floor + 1)
    }

    /// The shelf's Highlight width row (#1680): both edges are
    /// Core's, which clamps the stored value to them.
    static let highlightWidth: ClosedRange<Double> =
        Double(
            KiwiShelf.highlightWidthRange.lowerBound
        )...Double(
            KiwiShelf.highlightWidthRange.upperBound
        )

    /// The shelf's Handle thickness row (#3513): both edges are
    /// Core's, which clamps the stored value to them.
    static let handleThickness: ClosedRange<Double> =
        Double(
            KiwiShelf.handleThicknessRange.lowerBound
        )...Double(
            KiwiShelf.handleThicknessRange.upperBound
        )

    /// The shelf's Border width row (#1679): both edges are
    /// Core's, which clamps the stored value to them.
    static let borderWidth: ClosedRange<Double> =
        Double(
            KiwiShelf.borderWidthRange.lowerBound
        )...Double(
            KiwiShelf.borderWidthRange.upperBound
        )

    /// The curated top of both gap rows, one number so the two
    /// sliders beside each other stop alike (#1695).
    static let gapCeiling: Double = 40

    /// The shelf's Item gap row: the Core floor up to
    /// `gapCeiling`.
    static let itemGap: ClosedRange<Double> =
        Double(KiwiShelf.minItemGap)...gapCeiling

    /// The Space Bar's Glyph gap row (#1689): the Core floor up
    /// to `gapCeiling`.
    static let glyphGap: ClosedRange<Double> =
        Double(SpaceBarStyle.minGlyphGap)...gapCeiling

    /// The Space Bar minimum row, in percent: both edges are
    /// Core's, which clamps the stored value to them (#1517).
    static let minimum: ClosedRange<Double> =
        Double(
            KiwiShelf.minimumRange.lowerBound
        )...Double(
            KiwiShelf.minimumRange.upperBound
        )

    /// The Space Bar's Spring delay row, in the seconds the row
    /// shows; `springDelayRange` is the milliseconds it stores.
    static let springDelaySeconds: ClosedRange<Double> = {
        let stored = SpaceBarStyle.springDelayRange
        let floor = Double(stored.lowerBound) / 1000
        let ceiling = Double(stored.upperBound) / 1000
        return floor...ceiling
    }()
}
