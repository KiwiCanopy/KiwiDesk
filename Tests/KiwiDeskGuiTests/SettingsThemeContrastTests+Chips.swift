import SwiftUI
import Testing

@testable import KiwiDesk

/// The chip tiers' pairings (#2047), measured by the one contrast
/// suite and kept here for their length: each tier's ink over the
/// fills it layers on the grounds it is drawn on. The fills are
/// per-appearance tokens, so they are layered at the alpha each
/// resolves to.
extension SettingsThemeContrastTests {
    /// A segmented control's unselected label over its track, and
    /// over the hover lift above it, on every ground a picker
    /// stands on — the update window's tab strip on its ground,
    /// `card` (#3734).
    private static let segments: [Pairing] =
        [
            ("card", SettingsTheme.card),
            ("sunken", SettingsTheme.sunken),
            ("page", SettingsTheme.page),
        ].flatMap { name, ground in
            [
                Pairing(
                    "ink on a segmented track on \(name)",
                    SettingsTheme.ink,
                    on: ground,
                    layers: [SettingsTheme.trackFill]
                ),
                Pairing(
                    "ink on a hovered segment on \(name)",
                    SettingsTheme.ink,
                    on: ground,
                    layers: [
                        SettingsTheme.trackFill,
                        SettingsTheme.chipRest,
                    ]
                ),
            ]
        }

    /// A text button chip's label at rest, under the pointer and
    /// pressed — a monitor card's `+n` on `sunken`, the tray's and
    /// the collapsed screen-setups chip's on `card`, and every
    /// bordered action button (`ButtonChipStyle`, #2377) on the
    /// page and the floating panel too. A disabled one keeps the
    /// rest fill under `ink3` and takes the suite's 3.0 floor.
    private static let buttonChips: [Pairing] =
        [
            ("card", SettingsTheme.card),
            ("sunken", SettingsTheme.sunken),
            ("page", SettingsTheme.page),
            ("panel", SettingsTheme.panel),
        ].flatMap { name, ground in
            [
                Pairing(
                    "ink on a resting button chip on \(name)",
                    SettingsTheme.ink,
                    on: ground,
                    layers: [SettingsTheme.chipRest]
                ),
                Pairing(
                    "ink on a hovered button chip on \(name)",
                    SettingsTheme.ink,
                    on: ground,
                    layers: [SettingsTheme.chipHover]
                ),
                Pairing(
                    "ink on a pressed button chip on \(name)",
                    SettingsTheme.ink,
                    on: ground,
                    layers: [SettingsTheme.chipPressed]
                ),
                Pairing(
                    "ink3 on a disabled button chip on \(name)",
                    SettingsTheme.ink3,
                    on: ground,
                    layers: [SettingsTheme.chipRest],
                    floor: 3.0
                ),
            ]
        }

    /// A glyph-only icon chip's glyph over its lift, on every
    /// ground one is drawn on, at the glyph floor: `ink2` on a
    /// card row (and at rest beside text), in a sunken field (the
    /// search and recorder clears) and on the What's new trail
    /// banner's accent wash; `ink3` on the floating panel's close
    /// and the recorder's rejection row (card or sunken); `warningInk` on the
    /// conflict banner's amber. The trail banner draws its wash
    /// under the chip, the pairing the chip under the wash — a
    /// near-equal composite of two translucent layers.
    private static let iconChips: [Pairing] = [
        icon("ink2", SettingsTheme.ink2, on: "card", SettingsTheme.card),
        icon(
            "ink2",
            SettingsTheme.ink2,
            on: "card, resting",
            SettingsTheme.card,
            layer: SettingsTheme.chipRest
        ),
        icon(
            "ink2",
            SettingsTheme.ink2,
            on: "sunken",
            SettingsTheme.sunken
        ),
        icon(
            "ink2",
            SettingsTheme.ink2,
            on: "the trail banner",
            SettingsTheme.card,
            wash: (
                SettingsTheme.accent,
                Double(SettingsTheme.noticeFillOpacity)
            )
        ),
        icon("ink3", SettingsTheme.ink3, on: "panel", SettingsTheme.panel),
        icon("ink3", SettingsTheme.ink3, on: "card", SettingsTheme.card),
        icon(
            "ink3",
            SettingsTheme.ink3,
            on: "sunken",
            SettingsTheme.sunken
        ),
        icon(
            "warningInk",
            SettingsTheme.warningInk,
            on: "warningSurface",
            SettingsTheme.warningSurface
        ),
        // The recorder's conflict badge, warning or dead.
        icon(
            "warningInk",
            SettingsTheme.warningInk,
            on: "sunken",
            SettingsTheme.sunken
        ),
        icon(
            "danger",
            SettingsTheme.danger,
            on: "sunken",
            SettingsTheme.sunken
        ),
    ]

    /// A borderless menu or popover trigger's label under its lift
    /// (`menuTriggerHover`): `ink`, or `ink2` where an "Applies to"
    /// reach is shared, on the card rows that carry them, at the
    /// text floor.
    private static let triggerChips: [Pairing] = [
        Pairing(
            "ink on a hovered menu trigger on card",
            SettingsTheme.ink,
            on: SettingsTheme.card,
            layers: [SettingsTheme.chipHover]
        ),
        Pairing(
            "ink2 on a hovered menu trigger on card",
            SettingsTheme.ink2,
            on: SettingsTheme.card,
            layers: [SettingsTheme.chipHover]
        ),
        // A pop-up trigger's chevron held down
        // (`settingsPopUpTrigger()`, #3666).
        Pairing(
            "ink2 on a pressed pop-up trigger on card",
            SettingsTheme.ink2,
            on: SettingsTheme.card,
            layers: [SettingsTheme.chipPressed],
            floor: 3.0
        ),
    ]

    /// An update alert's plain button, held down — its deepest fill
    /// (#3937).
    private static let alertButtons: [Pairing] = [
        Pairing(
            "ink on a pressed update-alert button on card",
            SettingsTheme.ink,
            on: SettingsTheme.card,
            layers: UpdateAlertButtonStyle.fills(
                prominent: false,
                pressed: true,
                hovered: true
            )
        )
    ]

    private static func icon(
        _ inkName: String,
        _ ink: Color,
        on groundName: String,
        _ ground: Color,
        layer: Color = SettingsTheme.chipHover,
        wash: (color: Color, alpha: Double)? = nil
    ) -> Pairing {
        Pairing(
            "\(inkName) glyph on an icon chip on \(groundName)",
            ink,
            on: ground,
            layers: [layer],
            washedWith: wash,
            floor: 3.0
        )
    }

    /// A choice chip's label — a layer, a preset share or weight;
    /// unchosen it is a button chip's (`buttonChips`). The chosen
    /// choice chip is opaque accent, so its ground
    /// does not reach the label (#2047 amended, 5.0.0).
    private static let choiceChips: [Pairing] = [
        // Read from the chip itself, so a swapped ink reds here.
        Pairing(
            "the chosen choice chip's ink on its fill",
            ChoiceChip.ink(selected: true),
            on: ChoiceChip.fill(selected: true, hovering: false)
        )
    ]

    /// An empty lens's chip draws its lighter label on the page,
    /// chosen or not (#2103 ruling 50) — on the chosen accent, the
    /// accent's own secondary ink.
    private static let emptyLensChips: [Pairing] = [
        Pairing(
            "accentInkSecondary on an empty lens's chosen chip",
            SettingsTheme.accentInkSecondary,
            on: SettingsTheme.accent
        ),
        Pairing(
            "ink2 on an empty lens's chip",
            SettingsTheme.ink2,
            on: SettingsTheme.page,
            layers: [SettingsTheme.chipRest]
        ),
        Pairing(
            "ink2 on an empty lens's hovered chip",
            SettingsTheme.ink2,
            on: SettingsTheme.page,
            layers: [SettingsTheme.chipHover]
        ),
    ]

    static let chips: [Pairing] =
        segments + buttonChips + iconChips + triggerChips + choiceChips
        + alertButtons
        + emptyLensChips

    /// The opacity of the retired `primary` track, which read as a
    /// well in light — #2047's defect was dark alone — so its
    /// light separation is the floor the token may not drop under.
    private static let retiredTrackAlpha = 0.08

    /// A segmented track is a shape, not text: what keeps it
    /// visible is its composite separating from the ground it
    /// sits on, in both appearances, by no less than the retired
    /// track did in light on that same ground.
    @Test("a segmented track separates from every ground it sits on")
    func trackSeparatesFromItsGround() throws {
        let grounds = [
            ("card", SettingsTheme.card),
            ("sunken", SettingsTheme.sunken),
            ("page", SettingsTheme.page),
        ]
        for (name, ground) in grounds {
            // `primary` is itself translucent, so the retired
            // track drew at the product of the two alphas.
            let floor = try ThemeContrast.contrast(
                Color.primary,
                over: ground,
                inkAlpha: Self.retiredTrackAlpha
                    * ThemeContrast.resolvedAlpha(
                        Color.primary,
                        dark: false
                    ),
                dark: false
            )
            for dark in [false, true] {
                let track = try ThemeContrast.contrast(
                    SettingsTheme.trackFill,
                    over: ground,
                    inkAlpha: try ThemeContrast.resolvedAlpha(
                        SettingsTheme.trackFill,
                        dark: dark
                    ),
                    dark: dark
                )
                #expect(
                    track >= floor,
                    Comment(
                        rawValue: "\(name) "
                            + (dark ? "dark" : "light")
                            + String(
                                format: ": track %.3f under %.3f",
                                track,
                                floor
                            )
                    )
                )
            }
        }
    }
}
