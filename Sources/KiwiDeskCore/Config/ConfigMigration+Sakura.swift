import Foundation

/// Sakura as 6.3.0 shipped it, spelled as history for
/// `migratingLookColors` (#4090).
extension ConfigMigration {
    /// Whether the values `read` answers are that Sakura's.
    static func isSakura(_ read: (String) -> Any?) -> Bool {
        wears(
            palette: "Sunset",
            authored: sakuraAuthored,
            fromGlass: sakuraFromGlass,
            read
        )
    }

    /// What `Looks/bundled.json` authored.
    private static var sakuraAuthored: [String: Any] {
        [
            "space_bar.edge": "top",
            "app_bar.edge": "bottom",
            "kiwishelf.background_style": "boxed",
            "kiwishelf.fill_fade": 50,
            "kiwishelf.outer_margin": 10,
            "kiwishelf.corner_roundness": 100,
            "kiwishelf.thickness": 44,
            "kiwishelf.handle_thickness": 5,
            "kiwishelf.item_gap": 10,
            "kiwishelf.highlight_width": 3,
            "kiwishelf.border": true,
            "kiwishelf.border_width": 1,
            "kiwishelf.font_family": "Hiragino Sans",
            "kiwishelf.font_weight": 600,
            "border.sheen": 0.6,
            "border.width": 5,
            "border.corner_style": "rounded",
            "border.glow": true,
            "border.glow_size": 0,
            "gap.global": [
                "outer": ["top": 16, "bottom": 16, "left": 16, "right": 16],
                "inner": ["horizontal": 16, "vertical": 16],
            ],
        ]
    }

    /// The rest, which it took from Glass, the same on every screen.
    private static var sakuraFromGlass: [String: Any] {
        [
            "app_bar.active_indicator": "edge_mark",
            "kiwishelf.alignment": "center",
            "kiwishelf.background_fit": "hug",
            "kiwishelf.dim_factor": 0.4,
            "kiwishelf.font_size": 0,
            "kiwishelf.glyph_size": 0,
            "kiwishelf.icon_source": "app_image",
            "kiwishelf.inner_margin": 0,
            "kiwishelf.liquid_glass": true,
            "kiwishelf.order": "spaces_first",
            "kiwishelf.pocket_edge": "top",
            "kiwishelf.pocket_position": 82,
            "kiwishelf.reading_contrast": 2.2,
            "kiwishelf.tint_hub_and_plates": true,
            "space_bar.active_dim_factor": 0.6,
            "space_bar.active_indicator": "outline",
            "space_bar.glyph_gap": 0,
        ]
    }
}
