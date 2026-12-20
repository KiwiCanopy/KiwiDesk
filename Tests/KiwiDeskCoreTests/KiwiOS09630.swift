import Foundation

@testable import KiwiDeskCore

/// 6.3.0's KiwiOS 09 as it was worn: its authored style over Glass's,
/// in Clean Light. Frozen, so a later retune of KiwiOS 09, Glass or
/// Clean Light leaves `KiwiOS09BorderMigrationTests` alone.
enum KiwiOS09630 {
    static let look = ShelfLook(
        name: "KiwiOS 09",
        style: authored.merging(fromGlass) { $1 },
        colors: cleanLight
    )

    private static let authored: [String: JSONValue] = [
        "app_bar.edge": .string("top"),
        "kiwishelf.background_fit": .string("full"),
        "kiwishelf.corner_roundness": .number(0),
        "kiwishelf.thickness": .number(24),
        "kiwishelf.handle_thickness": .number(4),
        "kiwishelf.liquid_glass": .bool(false),
        "kiwishelf.border": .bool(true),
        "kiwishelf.border_width": .number(1),
        "kiwishelf.font_family": .string("Geneva"),
        "border.sheen": .number(0.25),
        "border.width": .number(2),
        "border.corner_style": .string("square"),
        "border.glow": .bool(false),
        "border.glow_size": .number(0),
        "gap.global": .object([
            "outer": .object([
                "top": .number(6), "bottom": .number(6),
                "left": .number(6), "right": .number(6),
            ]),
            "inner": .object([
                "horizontal": .number(6), "vertical": .number(6),
            ]),
        ]),
    ]

    static let fromGlass: [String: JSONValue] = [
        "app_bar.active_indicator": .string("edge_mark"),
        "kiwishelf.alignment": .string("center"),
        "kiwishelf.background_style": .string("plain"),
        "kiwishelf.dim_factor": .number(0.4),
        "kiwishelf.fill_fade": .number(100),
        "kiwishelf.font_size": .number(0),
        "kiwishelf.font_weight": .number(400),
        "kiwishelf.glyph_size": .number(0),
        "kiwishelf.highlight_width": .number(2),
        "kiwishelf.icon_source": .string("app_image"),
        "kiwishelf.inner_margin": .number(0),
        "kiwishelf.item_gap": .number(6),
        "kiwishelf.order": .string("spaces_first"),
        "kiwishelf.outer_margin": .number(0),
        "kiwishelf.pocket_edge": .string("top"),
        "kiwishelf.pocket_position": .number(82),
        "kiwishelf.reading_contrast": .number(2.2),
        "kiwishelf.tint_hub_and_plates": .bool(true),
        "space_bar.active_dim_factor": .number(0.6),
        "space_bar.active_indicator": .string("outline"),
        "space_bar.edge": .string("top"),
        "space_bar.glyph_gap": .number(0),
    ]

    /// With the handle its catalog painted from the accent.
    private static let cleanLight = [
        "kiwishelf.handle_color": "#0A84FF",
        "kiwishelf.item_color": "#1C1C1E",
        "kiwishelf.active_item_color": "#0A84FF",
        "kiwishelf.highlight_color": "#0A84FF",
        "kiwishelf.hover_fill_color": "#0A84FF80",
        "kiwishelf.hover_item_color": "#1C1C1E",
        "kiwishelf.fill_color": "#F2F2F7B3",
        "kiwishelf.border_color": "#1C1C1E",
        "kiwishelf.group_badge_color": "#636366",
        "kiwishelf.group_badge_text_color": "#FFFFFF",
        "space_bar.focused_item_color": "#FF9F0A",
        "space_bar.focused_highlight_color": "",
        "border.focused_color": "#0A84FF",
        "border.unfocused_color": "#8E8E93D9",
        "pocket.color": "#0A84FF",
    ]
}
