import CoreGraphics
import Foundation

/// What a look file may hold, as the KiwiDesk-Looks gallery's
/// `schema/keys.json` describes it (#3892): the look format, each
/// style path's value rule, the colour paths and which colours may
/// be Automatic. Every rule is read from the type or constant the
/// path's setter parses and clamps with, so `kiwidesk look-schema`
/// prints the vocabulary this build reads. `LookSchemaTests` holds
/// the rules to `LookKeys.all` and to the stored value's kind.
public enum LookSchema {
    /// The value a style path takes on import, in the form a look
    /// file stores it: a setter may take more (a weight name), which
    /// an exported look never writes.
    public enum Rule: Equatable, Sendable {
        case bool
        /// A number the setter keeps within these ends; nil is an
        /// end it leaves open, since a setter clamps rather than
        /// refuses past a floor alone.
        case number(min: Double?, max: Double?)
        /// One of the setter's enum cases, by raw value.
        case choice([String])
        /// A non-blank font family name; `KiwiShelf.systemFontFamily`
        /// is the system font, and a blank name is refused.
        case font
        /// The global gaps' `inner` / `outer` table (`GapSetting.stored`).
        case gaps
    }

    /// The rule for every path in `LookKeys.all`.
    public static var rules: [String: Rule] {
        var out = shelfRules.reduce(into: [:]) { map, entry in
            map["kiwishelf.\(entry.key)"] = entry.value
        }
        out.merge(barAndBorderRules) { first, _ in first }
        for path in LookKeys.motion { out[path] = .bool }
        return out
    }

    private static var shelfRules: [String: Rule] {
        typealias Shelf = KiwiShelf
        let length = Double(KiwiShelfCommandSetting.lengthFloor)
        return [
            "alignment": choice(Shelf.Alignment.self),
            "order": choice(Shelf.Order.self),
            "thickness": floor(Shelf.minThickness),
            "outer_margin": floor(Shelf.minMargin),
            "inner_margin": floor(Shelf.minMargin),
            "background_style": choice(Shelf.BackgroundStyle.self),
            "liquid_glass": .bool,
            "background_fit": choice(Shelf.BackgroundFit.self),
            "corner_roundness": .number(min: length, max: nil),
            "border": .bool,
            "border_width": range(Shelf.borderWidthRange),
            "highlight_width": range(Shelf.highlightWidthRange),
            "handle_thickness": range(Shelf.handleThicknessRange),
            "item_gap": floor(Shelf.minItemGap),
            "glyph_size": .number(min: length, max: nil),
            "font_size": .number(min: length, max: nil),
            "font_family": .font,
            "font_weight": .number(
                min: Double(Shelf.fontWeightRange.lowerBound),
                max: Double(Shelf.fontWeightRange.upperBound)
            ),
            "icon_source": choice(BarAppIconSource.self),
            "dim_factor": range(AppBarStyle.dimRange),
            "fill_fade": range(Shelf.fillFadeRange),
            "reading_contrast": .number(
                min: Shelf.readingContrastRange.lowerBound,
                max: Shelf.readingContrastRange.upperBound
            ),
            "tint_hub_and_plates": .bool,
            "pocket_edge": choice(AppBarEdge.self),
            "pocket_position": range(Shelf.pocketPositionRange),
        ]
    }

    private static var barAndBorderRules: [String: Rule] {
        [
            "space_bar.edge": choice(AppBarEdge.self),
            "app_bar.edge": choice(AppBarEdge.self),
            "space_bar.active_indicator":
                choice(SpaceBarStyle.ActiveIndicator.self),
            "space_bar.glyph_gap": floor(SpaceBarStyle.minGlyphGap),
            "space_bar.active_dim_factor": range(AppBarStyle.dimRange),
            "app_bar.active_indicator":
                choice(AppBarStyle.ActiveIndicator.self),
            "border.sheen": range(BorderStyle.sheenRange),
            "border.width": range(
                BorderStyle.minWidth...BorderStyle.maxWidth
            ),
            "border.corner_style": choice(BorderStyle.CornerStyle.self),
            "border.glow": .bool,
            // A negative glow size is refused (`BorderCommandSetting`).
            "border.glow_size": range(0...BorderStyle.maxGlowSize),
            "gap.global": .gaps,
        ]
    }

    private static func choice<T: CaseIterable & RawRepresentable>(
        _ type: T.Type
    ) -> Rule where T.RawValue == String {
        .choice(type.allCases.map(\.rawValue))
    }

    private static func floor(_ low: CGFloat) -> Rule {
        .number(min: Double(low), max: nil)
    }

    private static func range(_ range: ClosedRange<CGFloat>) -> Rule {
        .number(
            min: Double(range.lowerBound),
            max: Double(range.upperBound)
        )
    }
}
