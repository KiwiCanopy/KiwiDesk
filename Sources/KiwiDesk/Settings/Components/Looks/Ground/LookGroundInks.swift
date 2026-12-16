import KiwiDeskCore
import SwiftUI

/// The colours a look's ground is drawn in (#3927), every one
/// derived from the look, so a palette change reaches the pattern.
struct LookGroundInks: Equatable {
    /// The shelf colour over the night.
    let base: String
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

    /// `accent` laid over the base at `share`, unrounded, where
    /// `litHex` is not: 8-bit steps between neighbouring slices of a
    /// wallpaper show as stripes of other hues.
    func lit(_ share: Double) -> Color {
        Color(kiwiHex: accent, share: share, over: base)
    }

    func litHex(_ share: Double) -> String {
        Self.mix(accent, share, over: base)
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
    /// The WCAG luminance above which a shelf colour is light.
    static let lightShelf = 0.5
    /// The white a dark shelf colour takes to stand in daylight.
    static let dayLift = 0.85
    /// The share of a light shelf colour the ground takes.
    static let lightTint = 0.14
}
