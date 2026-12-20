import Foundation

@testable import KiwiDeskCore

/// 6.3.0's Sakura as it was worn: its authored style over Glass's,
/// in Sunset. Frozen, so a later retune of Sakura, Glass or Sunset
/// leaves `LookColorsMigrationTests` alone.
enum Sakura630 {
    static let look = ShelfLook(
        name: "Sakura",
        style: authored.merging(fromGlass) { $1 },
        colors: sunset
    )

    private static let authored: [String: JSONValue] = [
        "space_bar.edge": .string("top"),
        "app_bar.edge": .string("bottom"),
        "kiwishelf.background_style": .string("boxed"),
        "kiwishelf.fill_fade": .number(50),
        "kiwishelf.outer_margin": .number(10),
        "kiwishelf.corner_roundness": .number(100),
        "kiwishelf.thickness": .number(44),
        "kiwishelf.handle_thickness": .number(5),
        "kiwishelf.item_gap": .number(10),
        "kiwishelf.highlight_width": .number(3),
        "kiwishelf.border": .bool(true),
        "kiwishelf.border_width": .number(1),
        "kiwishelf.font_family": .string("Hiragino Sans"),
        "kiwishelf.font_weight": .number(600),
        "border.sheen": .number(0.6),
        "border.width": .number(5),
        "border.corner_style": .string("rounded"),
        "border.glow": .bool(true),
        "border.glow_size": .number(0),
        "gap.global": .object([
            "outer": .object([
                "top": .number(16), "bottom": .number(16),
                "left": .number(16), "right": .number(16),
            ]),
            "inner": .object([
                "horizontal": .number(16), "vertical": .number(16),
            ]),
        ]),
    ]

    private static let fromGlass: [String: JSONValue] = [
        "app_bar.active_indicator": .string("edge_mark"),
        "kiwishelf.alignment": .string("center"),
        "kiwishelf.background_fit": .string("hug"),
        "kiwishelf.dim_factor": .number(0.4),
        "kiwishelf.font_size": .number(0),
        "kiwishelf.glyph_size": .number(0),
        "kiwishelf.icon_source": .string("app_image"),
        "kiwishelf.inner_margin": .number(0),
        "kiwishelf.liquid_glass": .bool(true),
        "kiwishelf.order": .string("spaces_first"),
        "kiwishelf.pocket_edge": .string("top"),
        "kiwishelf.pocket_position": .number(82),
        "kiwishelf.reading_contrast": .number(2.2),
        "kiwishelf.tint_hub_and_plates": .bool(true),
        "space_bar.active_dim_factor": .number(0.6),
        "space_bar.active_indicator": .string("outline"),
        "space_bar.glyph_gap": .number(0),
    ]

    /// With the handle its catalog painted from the accent.
    private static let sunset = [
        "kiwishelf.handle_color": "#FF8099",
        "kiwishelf.item_color": "#FFFFFF",
        "kiwishelf.active_item_color": "#FF8099",
        "kiwishelf.highlight_color": "#FF8099",
        "kiwishelf.hover_fill_color": "#FF809980",
        "kiwishelf.hover_item_color": "#FFFFFF",
        "kiwishelf.fill_color": "#2C2C2EB3",
        "kiwishelf.border_color": "#FFFFFF59",
        "kiwishelf.group_badge_color": "#A8466A",
        "kiwishelf.group_badge_text_color": "#FFFFFF",
        "space_bar.focused_item_color": "#64D2FF",
        "space_bar.focused_highlight_color": "",
        "border.focused_color": "#FF8099",
        "border.unfocused_color": "#6A665EE6",
        "pocket.color": "#FF8099",
    ]
}
