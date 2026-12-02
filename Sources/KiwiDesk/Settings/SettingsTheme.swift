import AppKit
import SwiftUI

/// Settings window colour and shape tokens (#678).
///
/// Dynamic `Color` values wrapping `NSColor(name:dynamicProvider:)`.
/// Hex pairs are pinned by `SettingsThemeTokenTests`.
enum SettingsTheme {

    // MARK: - Surfaces

    /// Window background behind all content.
    static let page = token(light: 0xF1_F3_ED, dark: 0x00_00_00)

    /// Containers and rows: cards, section containers, footer.
    static let card = token(light: 0xFF_FF_FF, dark: 0x08_12_0C)

    /// The header bar's ground: white as a card in light, the page's
    /// black in dark, where its hairline is what shapes it.
    static let headerGround = token(light: 0xFF_FF_FF, dark: 0x00_00_00)

    /// Preview column panel background.
    static let panel = token(light: 0xF4_F6_F1, dark: 0x08_12_0C)

    /// A tile's or card's edge under the pointer (#3040, #3042): a
    /// neutral of its own, never an alias of an ink, 3:1 or more on
    /// every ground it crosses, apart from `accent` by the
    /// colour-vision floor.
    static let hoverEdge = token(
        light: 0x64_72_6A,
        dark: 0xE6_EC_E6
    )

    /// The shadow under a risen tile or card (#3042). In dark it
    /// barely shows on the black page; the rise carries that mode.
    static let hoverRiseShadow = token(
        light: 0x12_25_1A,
        dark: 0x00_00_00,
        lightAlpha: 0.20,
        darkAlpha: 0.80
    )

    /// Disclosure interiors and filled chips.
    static let sunken = token(light: 0xF4_F7_F1, dark: 0x0F_1B_13)

    /// Desktop-dark plate behind Home card picture (#786).
    static let previewPlate = token(
        light: 0x12_25_1A,
        dark: 0x12_25_1A
    )

    /// A look's picture (#1740): the night beneath its shelf
    /// colour, its windows' paper and their placeholder lines —
    /// fixed in both modes, since the picture is a desk.
    static let lookGround = token(light: 0x0D_0D_12, dark: 0x0D_0D_12)
    static let lookWindow = token(light: 0xE8_E6_EE, dark: 0xE8_E6_EE)
    /// The look picker's glass drop (#3777): its body, edge, deepest.
    static let dropBody = token(light: 0x7F_8A_84, dark: 0x7F_8A_84)
    static let dropEdge = token(light: 0x3E_49_44, dark: 0x3E_49_44)
    static let dropDeep = token(light: 0x16_20_1B, dark: 0x16_20_1B)
    static let lookWindowLine = token(
        light: 0xC9_C7_D0,
        dark: 0xC9_C7_D0
    )

    /// KiwiVision's veil in its picture (#2103): black in both
    /// appearances, since the plate's dim is always black.
    static let visionVeil = token(light: 0x00_00_00, dark: 0x00_00_00)

    /// Plate light ink fallback when palette ink sinks into `previewPlate`.
    static let plateInk = token(
        light: 0xEA_F3_EE,
        dark: 0xEA_F3_EE
    )

    // MARK: - Light plate (#2859)

    /// The light plate a picture draws on in light mode, and the
    /// plate's own paint. Fixed in both modes: `HomeCardPlate.palette`
    /// picks the plate, the token never repaints.
    static let lightPlate = token(light: 0xDF_E6_DC, dark: 0xDF_E6_DC)
    static let lightEdge = token(light: 0xC6_CF_C4, dark: 0xC6_CF_C4)
    /// The keyboard board's edge on the light plate (#3040).
    static let lightBoardEdge = token(
        light: 0x8E_9A_8E,
        dark: 0x8E_9A_8E
    )
    static let lightWell = token(light: 0xEC_F0_EA, dark: 0xEC_F0_EA)
    static let lightWindow = token(light: 0xF8_FA_F6, dark: 0xF8_FA_F6)
    static let lightOutline = token(light: 0xBC_C5_BA, dark: 0xBC_C5_BA)
    static let lightGhost = token(light: 0xD5_DC_D2, dark: 0xD5_DC_D2)
    static let lightGhostEdge = token(light: 0xA1_AC_A1, dark: 0xA1_AC_A1)
    static let lightGap = token(light: 0xB6_BF_B5, dark: 0xB6_BF_B5)
    static let lightFrame = token(light: 0xA6_B0_A6, dark: 0xA6_B0_A6)
    static let lightMark = token(light: 0x6E_7C_71, dark: 0x6E_7C_71)
    /// Captions, readouts and fallback ink on the light plate.
    static let lightInk = token(light: 0x2B_3B_31, dark: 0x2B_3B_31)
    /// The brand's marks on the light plate, 3:1 or more on it.
    static let lightAccent = token(light: 0x4F_7A_2B, dark: 0x4F_7A_2B)

    // MARK: - Keyboard preview (#678)

    /// Unbound key fill on keyboard preview.
    static let keyFree = token(
        light: 0x37_46_3B,
        dark: 0x37_46_3B
    )

    /// A bound key's glyph on the accent fill, fixed whatever
    /// plate the board takes (#2859).
    static let keyGlyph = token(light: 0x12_25_1A, dark: 0x12_25_1A)

    /// Dashed warning ring on free key macOS owns under shown modifier
    /// (`KeyboardRingSeparationTests`).
    static let keyReserved = token(
        light: 0xE0_A3_4A,
        dark: 0xE0_A3_4A
    )

    /// Solid ring on key in conflict with user binding or macOS reservation.
    static let keyConflict = token(
        light: 0xB0_3A_2A,
        dark: 0xB0_3A_2A
    )

    // MARK: - Borders

    /// Container border hairline: card, section, header, footer.
    static let hairline = token(
        light: 0xD6_DC_D1,
        dark: 0x2B_45_34
    )

    /// A rule that is no plane's edge: between a card's groups or
    /// entries, between chips in a strip. Under `hairline`, so it
    /// never competes with the edge of what holds it.
    static let hairlineSubtle = token(
        light: 0xE4_E9_E1,
        dark: 0x1A_2C_20
    )

    /// Inset light line separating dark planes in dark mode only.
    static let planeRing = token(
        light: 0xFF_FF_FF,
        dark: 0xFF_FF_FF,
        lightAlpha: 0,
        darkAlpha: 0.14
    )

    /// A chip's resting fill — its shape — and a full-row
    /// entry's lift, on every chip tier (#1520, #2047).
    static let chipRest = token(
        light: 0x12_25_1A,
        dark: 0xE6_EC_E6,
        lightAlpha: 0.06,
        darkAlpha: 0.10
    )

    /// Any chip tier under the pointer: the ruled lift (#1520,
    /// #2047).
    static let chipHover = token(
        light: 0x12_25_1A,
        dark: 0xE6_EC_E6,
        lightAlpha: 0.11,
        darkAlpha: 0.16
    )

    /// The same chip held down: deeper than the lift.
    static let chipPressed = token(
        light: 0x12_25_1A,
        dark: 0xE6_EC_E6,
        lightAlpha: 0.16,
        darkAlpha: 0.22
    )

    /// A marked jump chip's accent wash over its pointer fill, on
    /// `page` (#1520, #1173); colour-vision checked against a
    /// resting and a hovered neighbour (`ChipMarkSeparationTests`).
    static let chipMarked = token(
        light: 0x8D_B3_54,
        dark: 0xAA_CB_5D,
        lightAlpha: 0.50,
        darkAlpha: 0.32
    )

    /// The chosen icon cell's wash, on `card` — its own value, since
    /// the jump chip's leaves too little to a hovered cell there.
    /// Its glyph held down measures to the non-text floor.
    static let iconCellMarked = token(
        light: 0x8D_B3_54,
        dark: 0xAA_CB_5D,
        lightAlpha: 0.50,
        darkAlpha: 0.36
    )

    /// A text button chip's edge, constant in every state — what
    /// tells it from a passive hairline capsule (#1520 amendments
    /// 5, 6).
    static let chipEdge = token(
        light: 0x12_25_1A,
        dark: 0x7A_95_83,
        lightAlpha: 0.18
    )

    /// A segmented control's track — fill and rim — the well its
    /// segments sit in (#2047).
    static let trackFill = token(
        light: 0x12_25_1A,
        dark: 0xE6_EC_E6,
        lightAlpha: 0.09,
        darkAlpha: 0.12
    )

    // MARK: - Ink

    /// Primary text: titles, row labels, card headings.
    static let ink = token(light: 0x12_25_1A, dark: 0xE6_EC_E6)

    /// Values and row detail — a card's answer subtitle, a
    /// slider's readout.
    static let ink2 = token(light: 0x55_63_5C, dark: 0xA8_B3_A9)

    /// Captions and disclosure hints; contrast is tested across surfaces
    /// (`SettingsThemeContrastTests`).
    static let ink3 = token(light: 0x64_72_6A, dark: 0x98_A2_96)

    /// Small-caps group heading label.
    static let groupHeading = token(
        light: 0x50_6C_37,
        dark: 0x9B_B0_7E
    )

    // MARK: - Accent

    /// KiwiDesk green accent, brighter on dark's black page.
    static let accent = token(light: 0x8D_B3_54, dark: 0xAA_CB_5D)

    /// Text and glyphs drawn on `accent` (dark in both modes for contrast).
    static let accentInk = token(
        light: 0x12_25_1A,
        dark: 0x12_25_1A
    )

    /// Secondary text on `accent` — Jump to window's Space and
    /// number columns on the selected row (#1875): `accentInk`
    /// mixed toward the accent, opaque so the pair stays measured.
    static let accentInkSecondary = token(
        light: 0x2B_41_26,
        dark: 0x2B_41_26
    )

    /// The accent seal's PRESSED fill — the accent darkened
    /// toward `accentInk`, the same 12% step in each mode, so
    /// a press reads alike under either accent (#1198).
    static let accentPressed = token(
        light: 0x7E_A2_4D,
        dark: 0x98_B7_55
    )

    /// The accent seal's DISABLED fill: `ink2`'s own hue and
    /// saturation lifted to the one lightness that clears 3:1
    /// against `accentInk` above it AND against every ground the
    /// seal is drawn on — the near-black save pill and the
    /// tour's light card alike. Draining the hue is what makes
    /// it read as unavailable rather than merely dim, and it
    /// stays OPAQUE so the label is measured against this fill
    /// rather than against a ground the style cannot know
    /// (#1198).
    static let accentDisabled = token(
        light: 0x6C_7E_75,
        dark: 0x6C_7E_75
    )

    /// Switch knob riding an accent track.
    static let onAccentKnob = token(
        light: 0xFF_FF_FF,
        dark: 0x12_25_1A
    )

    /// Floating save pill plate (#678).
    static let savePill = token(
        light: 0x12_25_1A,
        dark: 0x08_12_0C
    )

    /// Text on save pill (light in both modes).
    static let savePillInk = token(
        light: 0xEA_F3_EE,
        dark: 0xEA_F3_EE
    )

    /// Kiwi Gold: the update window's Highlights edge, ★ and
    /// spotlight symbols (#1542, #2038) — marks only, never text,
    /// so its floor is colour-vision separation from the washed
    /// card (`HighlightSeparationTests`), not a luminance ratio;
    /// `HighlightNeverInksTextTests` holds the "never text".
    static let highlight = token(light: 0xE0_A8_00, dark: 0xED_B2_1C)

    // MARK: - States

    /// Paused bar and first-run banner fill.
    static let warningSurface = token(
        light: 0xFD_F1_DD,
        dark: 0x13_23_18
    )

    /// Warning text and glyphs (4.5:1 contrast on `warningSurface`).
    static let warningInk = token(
        light: 0x9A_62_00,
        dark: 0xE0_A3_4A
    )

    /// Destructive text and glyphs.
    static let danger = token(light: 0xB0_3A_2A, dark: 0xE0_82_76)

    // MARK: - Construction

    /// Dynamic colour from light/dark pair using `bestMatch` for appearance.
    private static func token(
        light: UInt32,
        dark: UInt32,
        lightAlpha: CGFloat = 1,
        darkAlpha: CGFloat = 1
    ) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                let isDark =
                    appearance.bestMatch(
                        from: [.aqua, .darkAqua]
                    ) == .darkAqua
                return srgb(
                    isDark ? dark : light,
                    alpha: isDark ? darkAlpha : lightAlpha
                )
            }
        )
    }

    private static func srgb(
        _ hex: UInt32,
        alpha: CGFloat
    ) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
