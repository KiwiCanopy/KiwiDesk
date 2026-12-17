import KiwiDeskCore
import SwiftUI

/// The colours a look's ground is drawn in (#3927), every one
/// derived from the look, so a palette change reaches the pattern.
struct LookGroundInks: Equatable {
    /// The shelf colour over the night.
    let base: String
    /// What the accent is laid over: the base, and a grey one tinted
    /// toward it, as a colour over grey turns to mud (#3925).
    let soil: String
    /// The base sunk toward the night, for the far corner.
    let deep: String
    /// A daylight ground: a light shelf's own (Classic), or a dark
    /// one's colour lifted as far, under a light wallpaper (#3925).
    let day: String
    /// The light shelf's own grey: its colour under a little of its
    /// ink, as Mac OS 9's Platinum.
    let stone: String
    /// The focus colour, which lights the ground.
    let accent: String
    /// The Space Bar's focused colour, a sparing second ink.
    let second: String
    /// The accent turned a little up the spectrum, for the body of a
    /// sheet whose edge is lit in the accent (Glass).
    let cool: String
    /// The accent turned a little down it, for a sky at dawn, and the
    /// soil under it (Sakura).
    let dusk: String
    let duskSoil: String

    init(_ settings: TilingSettings) {
        let shelf = settings.kiwishelf
        // A Fill with no colour keeps a hidden hue (#2569).
        let fill = shelf.hasFill ? Self.opaque(shelf.fillColor) : Self.night
        let ground = Self.mix(
            fill,
            Self.share(of: fill),
            over: Self.night
        )
        base = ground
        deep = Self.mix(Self.night, Self.sink, over: ground)
        accent = Self.opaque(settings.borderStyle.focusedColor)
        second = Self.opaque(
            settings.spaceBarStyle.focusedItemColor
        )
        cool = HexColor.turned(accent, by: Self.coolTurn)
        dusk = HexColor.turned(accent, by: Self.duskTurn)
        soil = Self.soil(under: accent, over: ground)
        duskSoil = Self.soil(under: dusk, over: ground)
        let light = (ColorVision.luminance(fill) ?? 0) > Self.lightShelf
        day = Self.mix("#FFFFFF", light ? 0.5 : Self.dayLift, over: fill)
        stone = Self.mix(
            Self.opaque(shelf.itemColor),
            0.05,
            over: fill
        )
    }

    /// How much of the shelf colour the ground takes: whole, save a
    /// light colour, which only tints the night — laid whole it greys
    /// the desk into the windows, the light bar no longer stands out
    /// (#3494) and the ring fails on it. Classic's own pattern stands
    /// on daylight instead, blue behind the bar.
    static func share(of fill: String) -> Double {
        (ColorVision.luminance(fill) ?? 0) > lightShelf ? lightTint : 1
    }

    /// `accent` laid over the soil at `share`.
    func lit(_ share: Double) -> Color {
        Color(kiwiHex: litHex(share))
    }

    func litHex(_ share: Double) -> String {
        Self.mix(accent, share, over: soil)
    }

    /// `cool` laid over the base at `share`.
    func coolHex(_ share: Double) -> String {
        Self.mix(cool, share, over: base)
    }

    /// `dusk` laid over its soil at `share`.
    func dusky(_ share: Double) -> Color {
        Color(kiwiHex: duskHex(share))
    }

    func duskHex(_ share: Double) -> String {
        Self.mix(dusk, share, over: duskSoil)
    }

    /// A grey `ground` in a little of `ink`'s hue; a ground with a
    /// colour of its own stays.
    private static func soil(
        under ink: String,
        over ground: String
    ) -> String {
        guard let own = HexColor.saturation(ground), own < greyShelf
        else { return ground }
        return HexColor.tinted(ground, toward: ink, soilTint)
    }

    /// `accent` lifted toward white, for a highlight's edge.
    func bright(_ lift: Double = 0.45) -> Color {
        Color(kiwiHex: Self.mix("#FFFFFF", lift, over: accent))
    }

    static func mix(
        _ top: String,
        _ share: Double,
        over bottom: String
    ) -> String {
        let alpha = Int((min(max(share, 0), 1) * 255).rounded())
        let hex = opaque(top) + String(format: "%02X", alpha)
        return ColorVision.composite(hex, over: bottom) ?? bottom
    }

    /// A colour without the alpha it may carry.
    static func opaque(_ hex: String) -> String {
        guard HexColor.parse(hex) != nil else { return night }
        // `cleared` keeps the hue and zeroes the alpha's two digits.
        return String(KiwiShelf.cleared(hex).dropLast(2))
    }

    /// `SettingsTheme.lookGround`, as the hex the mixes take
    /// (`LookGroundTests` ▸ `nightIsTheToken`).
    static let night = "#0D0D12"
    /// How far the far corner sinks toward it.
    static let sink = 0.45
    /// The saturation under which a ground is a grey.
    static let greyShelf = 0.1
    /// How much of the ink's hue a grey ground takes. More costs the
    /// focus ring its contrast on Sakura first.
    static let soilTint = 0.3
    /// The turns in degrees: toward blue-green, and toward violet.
    static let coolTurn = 42.0
    static let duskTurn = -40.0
    /// The WCAG luminance above which a shelf colour is light.
    static let lightShelf = 0.5
    /// The white a dark shelf colour takes to stand in daylight.
    static let dayLift = 0.85
    /// The share of a light shelf colour the ground takes.
    static let lightTint = 0.14
}
