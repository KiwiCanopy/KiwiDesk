import Foundation

@testable import KiwiDeskCore

/// 6.2.1's Taskbar as it was worn: its authored style over Glass's, in
/// Slate. Frozen, so a later retune of Kiwi 11, Glass or Slate leaves
/// `SolidTaskbarMigrationTests` alone.
enum Taskbar621 {
    static let look = ShelfLook(
        name: "Taskbar",
        style: authored.merging(fromGlass) { $1 },
        colors: slate
    )

    private static let authored: [String: JSONValue] = [
        "space_bar.edge": .string("bottom"),
        "app_bar.edge": .string("bottom"),
        "kiwishelf.pocket_edge": .string("bottom"),
        "kiwishelf.background_fit": .string("full"),
        "kiwishelf.corner_roundness": .number(0),
        "kiwishelf.thickness": .number(44),
        "kiwishelf.handle_thickness": .number(6),
        "kiwishelf.liquid_glass": .bool(false),
        "kiwishelf.order": .string("apps_first"),
        "kiwishelf.alignment": .string("center"),
        "space_bar.active_indicator": .string("edge_mark"),
        "border.sheen": .number(0),
        "border.width": .number(3),
        "border.corner_style": .string("rounded"),
        "border.glow": .bool(false),
        "border.glow_size": .number(0),
        "gap.global": .object([
            "outer": .object([
                "top": .number(8), "bottom": .number(8),
                "left": .number(8), "right": .number(8),
            ]),
            "inner": .object([
                "horizontal": .number(8), "vertical": .number(8),
            ]),
        ]),
    ]

    static let fromGlass: [String: JSONValue] = [
        "app_bar.active_indicator": .string("edge_mark"),
        "kiwishelf.background_style": .string("plain"),
        "kiwishelf.border": .bool(false),
        "kiwishelf.border_width": .number(1),
        "kiwishelf.dim_factor": .number(0.4),
        "kiwishelf.fill_fade": .number(100),
        "kiwishelf.font_family": .string("System"),
        "kiwishelf.font_size": .number(0),
        "kiwishelf.font_weight": .number(400),
        "kiwishelf.glyph_size": .number(0),
        "kiwishelf.highlight_width": .number(2),
        "kiwishelf.icon_source": .string("app_image"),
        "kiwishelf.inner_margin": .number(0),
        "kiwishelf.item_gap": .number(6),
        "kiwishelf.outer_margin": .number(0),
        "kiwishelf.pocket_position": .number(82),
        "kiwishelf.reading_contrast": .number(2.2),
        "kiwishelf.tint_hub_and_plates": .bool(true),
        "space_bar.active_dim_factor": .number(0.6),
        "space_bar.glyph_gap": .number(0),
    ]

    /// With the handle its catalog painted from the accent.
    private static let slate = [
        "kiwishelf.handle_color": "#5E9EFF",
        "kiwishelf.item_color": "#E5E5EA",
        "kiwishelf.active_item_color": "#5E9EFF",
        "kiwishelf.highlight_color": "#5E9EFF",
        "kiwishelf.hover_fill_color": "#5E9EFF80",
        "kiwishelf.hover_item_color": "#FFFFFF",
        "kiwishelf.fill_color": "#2C2C2EB3",
        "kiwishelf.border_color": "#E5E5EA59",
        "kiwishelf.group_badge_color": "#636366",
        "kiwishelf.group_badge_text_color": "#FFFFFF",
        "space_bar.focused_item_color": "#FFB340",
        "space_bar.focused_highlight_color": "",
        "border.focused_color": "#5E9EFF",
        "border.unfocused_color": "#8E8E93E6",
        "pocket.color": "#5E9EFF",
    ]
}
