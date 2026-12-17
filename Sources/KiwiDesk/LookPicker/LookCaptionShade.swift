import CoreGraphics
import KiwiDeskCore
import SwiftUI

/// The shade behind the look picker's text, and the ink on it (#3976):
/// measured once on what lies there, as strong as that needs and in
/// its own tone. One rule for every backdrop; no look carries its own.
struct LookCaptionShade: Equatable, Sendable {
    /// Dark ink on a lightened ground, else light ink on a darkened one.
    let onLight: Bool
    /// What white turns to under the whole shade, or black where
    /// `onLight`: sRGB shares from 0 to 1.
    let tone: SIMD3<Float>
    /// The shade's share at its middle; 0 draws none.
    let strength: Float

    /// `color` under `share` of the shade. It multiplies, or screens
    /// where `onLight`: what is already dark, or light, stays, and a
    /// colour thins to another colour rather than to grey.
    func over(_ color: SIMD3<Float>, share: Float = 1) -> SIMD3<Float> {
        let amount = strength * share
        return onLight
            ? color + (1 - color) * tone * amount
            : color * (1 - (1 - tone) * amount)
    }

    // MARK: - Measuring

    /// WCAG's 4.5:1 for the small lines and 3:1 for the name, and a
    /// little more, since a cell is a mean.
    static let lineContrast = 4.8
    static let nameContrast = 3.2
    /// The share of the area that may miss them: a star or a hairline
    /// must not darken a whole night sky.
    static let specks = 0.005

    /// What `cells` need: the weakest shade that reads. The ink is dark
    /// where `known` says the ground is light, as a shipped drawing
    /// does (`LookPattern.isLight`); else it follows their mean.
    static func fitting(
        _ cells: [LookCaptionCell],
        onLight known: Bool? = nil
    ) -> LookCaptionShade {
        let count = cells.reduce(0) { $0 + $1.count }
        let light = cells.reduce(0.0) {
            $0 + luminance($1.color) * Double($1.count)
        }
        let onLight = known ?? (light > LookPicture.lightest * Double(count))
        let tone = tone(of: cells, onLight: onLight)
        func shade(_ strength: Float) -> LookCaptionShade {
            LookCaptionShade(onLight: onLight, tone: tone, strength: strength)
        }
        // What the whole shade cannot save, at its thin edge, would only
        // darken the rest.
        let cells = cells.filter { shade(1).contrast(on: $0) >= $0.contrast }
        let spare = Int(
            Double(cells.reduce(0) { $0 + $1.count }) * specks
        )
        func reads(_ strength: Float) -> Bool {
            let shade = shade(strength)
            var missed = 0
            for cell in cells where shade.contrast(on: cell) < cell.contrast {
                missed += cell.count
                if missed > spare { return false }
            }
            return true
        }
        if reads(0) { return shade(0) }
        var (low, high) = (Float(0), Float(1))
        for _ in 0..<10 {
            let middle = (low + high) / 2
            if reads(middle) { high = middle } else { low = middle }
        }
        return shade(high)
    }

    /// The ink's WCAG contrast on `cell` under its share of the shade.
    private func contrast(on cell: LookCaptionCell) -> Double {
        let ground = Self.luminance(over(cell.color, share: cell.share))
        let ink = onLight ? Self.darkInk : Self.lightInk
        return (max(ground, ink) + 0.05) / (min(ground, ink) + 0.05)
    }

    /// `SettingsTheme.lookGround` and `plateInk`
    /// (`LookCaptionShadeTests` ▸ `inksAreTheThemes`).
    static let darkInk = luminance(SIMD3(0x0D, 0x0D, 0x12) / 255)
    static let lightInk = luminance(SIMD3(0xEA, 0xF3, 0xEE) / 255)

    /// The area's own hue, read from its colourful cells; a grey area
    /// gives a grey. Dark enough for light ink on white, or light
    /// enough for dark ink on black.
    private static func tone(
        of cells: [LookCaptionCell],
        onLight: Bool
    ) -> SIMD3<Float> {
        var sum = SIMD3<Float>(repeating: 0)
        for cell in cells {
            let chroma = cell.color.max() - cell.color.min()
            let weight = (chroma * chroma + 0.000_1) * Float(cell.count)
            sum += cell.color * weight
        }
        guard sum.max() > 0 else { return SIMD3(repeating: onLight ? 1 : 0) }
        let hue = sum / sum.max()
        if onLight { return 1 - (1 - hue) * 0.35 }
        // Part of the way to grey: multiplied, a full hue deepens
        // itself, and Kiwi 11's blue turned violet.
        let dark = 1 - (1 - hue) * 0.92
        var (low, high) = (Float(0), Float(1))
        for _ in 0..<10 {
            let middle = (low + high) / 2
            if luminance(dark * middle) > 0.05 {
                high = middle
            } else {
                low = middle
            }
        }
        return dark * low
    }

    static func luminance(_ color: SIMD3<Float>) -> Double {
        ColorVision.luminance(
            red: Double(color.x),
            green: Double(color.y),
            blue: Double(color.z)
        )
    }
}

/// The spots behind the text of one colour, each a letter's stroke
/// wide, and the contrast the text on them needs.
struct LookCaptionCell: Equatable {
    let color: SIMD3<Float>
    let contrast: Double
    /// The shade's share there.
    var share: Float = 1
    var count = 1
}

/// Where the shade lies on one screen, in its points: an ellipse round
/// the three lines, and the button where the card has one (#3977),
/// thinning to nothing past them.
struct LookCaptionSeat: Equatable, Sendable {
    let screen: CGSize
    /// The whole text's place, which the shade is laid round.
    let text: CGRect
    /// The name, the line under it, and the shorter key hint: where
    /// letters stand, and so all that is measured.
    let name: CGRect
    let line: CGRect
    let hint: CGRect
    /// The button under them and its line; empty where the card has none.
    /// A rare failure runs wider, over the shade but unmeasured: room for
    /// it would darken the area behind every card.
    let button: CGRect

    init(_ geometry: LookPickerGeometry, hasButton: Bool) {
        screen = geometry.screen
        func row(_ width: CGFloat, _ top: CGFloat, _ height: CGFloat)
            -> CGRect
        {
            let width = min(width, geometry.screen.width)
            return CGRect(
                x: (geometry.screen.width - width) / 2,
                y: top,
                width: width,
                height: height
            )
        }
        name = row(
            geometry.nameSize * Self.nameShare,
            geometry.nameTop,
            geometry.nameSize * 1.2
        )
        line = row(Self.lineWidth, name.maxY, 26)
        hint = row(Self.hintWidth, line.maxY, 32)
        typealias Button = LookPickerWallpaperButton
        button = row(Self.hintWidth, hint.maxY, hasButton ? Button.depth : 0)
        text = [line, hint, button].reduce(name) { $0.union($1) }
    }

    /// Some twenty letters of a name; a longer one ends in the fade.
    static let nameShare: CGFloat = 11
    /// The longest line and the longest hint in any language
    /// (`LookPickerLineTests`).
    static let lineWidth: CGFloat = 600
    static let hintWidth: CGFloat = 360

    /// The contrast the letters at `point` need; nil where none stand,
    /// so a bright spot there asks for nothing.
    func need(at point: CGPoint) -> Double? {
        if name.contains(point) { return LookCaptionShade.nameContrast }
        return [line, hint, button].contains { $0.contains(point) }
            ? LookCaptionShade.lineContrast : nil
    }

    var ellipse: CGRect {
        text.insetBy(dx: -text.width * 0.5, dy: -text.height * 0.65)
    }

    /// The shade's share at `point`.
    func share(at point: CGPoint) -> Float {
        let across = (point.x - ellipse.midX) * 2 / ellipse.width
        let down = (point.y - ellipse.midY) * 2 / ellipse.height
        return Self.share(
            at: Float((across * across + down * down).squareRoot())
        )
    }

    /// The share at `distance` from the ellipse's centre, 1 at its
    /// edge: whole in the middle, then a long fade, or the shade reads
    /// as a plate.
    static func share(at distance: Float) -> Float {
        let t = min(max((1 - distance) / 0.65, 0), 1)
        return t * t * t * (t * (t * 6 - 15) + 10)
    }
}
