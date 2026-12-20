import Foundation

/// Kiwi 11's bar is solid (#3927, owner 2026-12-17): settings
/// wearing Taskbar unchanged, and a saved look that copies it, take
/// the solid fill (`SolidTaskbarMigrationTests`). Unchanged is
/// every colour and every styling value, so Slate on another look
/// and a bar the user touched keep theirs. Same formats as
/// `migratingLookNames`.
extension ConfigMigration {
    static let solidTaskbarFillPath = "kiwishelf.fill_color"
    static let solidTaskbarFill = "#2C2C2E"

    @Sendable
    static func migratingSolidTaskbar(_ data: Data) -> Data? {
        guard belowLookNamesFloor(data) else { return nil }
        return surgicallyApplying(
            data,
            rewriting: withSolidTaskbar,
            editing: solidTaskbarText
        )
    }

    /// An exported look file's body, under `look`; ungated, as
    /// `migratingLookNamesExport`.
    @Sendable
    static func migratingSolidTaskbarExport(_ data: Data) -> Data? {
        surgicallyApplying(
            data,
            rewriting: { node in
                guard var root = node as? [String: Any],
                    let look = root["look"] as? [String: Any],
                    let solid = solidTaskbarLook(look)
                else { return (node, false) }
                root["look"] = solid
                return (root, true)
            },
            editing: { _ in nil }
        )
    }

    private static func withSolidTaskbar(_ node: Any) -> (Any, Bool) {
        rewritingWornLooks(
            in: node,
            settings: solidTaskbarSettings,
            look: solidTaskbarLook,
            saved: solidTaskbarLook
        )
    }

    /// A `TilingSettings` object, its values read by dotted path.
    private static func solidTaskbarSettings(
        _ settings: [String: Any]
    ) -> [String: Any]? {
        guard isTaskbar({ lookValue(at: $0, in: settings) }),
            var shelf = settings[shelfKey] as? [String: Any]
        else { return nil }
        shelf["fill_color"] = solidTaskbarFill
        var out = settings
        out[shelfKey] = shelf
        return out
    }

    /// A look body or a saved look: its flat maps.
    private static func solidTaskbarLook(
        _ look: [String: Any]
    ) -> [String: Any]? {
        guard let style = look["style"] as? [String: Any],
            var colors = look["colors"] as? [String: Any],
            isTaskbar({ colors[$0] ?? style[$0] })
        else { return nil }
        colors[solidTaskbarFillPath] = solidTaskbarFill
        var out = look
        out["colors"] = colors
        return out
    }

    /// Whether the values `read` answers are Taskbar's as 6.2.1
    /// shipped it, or Kiwi 11's as 6.3.0 did where `fill` is the
    /// solid one.
    static func isTaskbar(
        fill: String? = nil,
        _ read: (String) -> Any?
    ) -> Bool {
        wears(
            palette: "Slate",
            fill: fill,
            authored: taskbarAuthored,
            fromGlass: taskbarFromGlass,
            read
        )
    }

    /// 6.2.1's Taskbar: what `Looks/bundled.json` authored.
    private static var taskbarAuthored: [String: Any] {
        [
            "space_bar.edge": "bottom",
            "app_bar.edge": "bottom",
            "kiwishelf.pocket_edge": "bottom",
            "kiwishelf.background_fit": "full",
            "kiwishelf.corner_roundness": 0,
            "kiwishelf.thickness": 44,
            "kiwishelf.handle_thickness": 6,
            "kiwishelf.liquid_glass": false,
            "kiwishelf.order": "apps_first",
            "kiwishelf.alignment": "center",
            "space_bar.active_indicator": "edge_mark",
            "border.sheen": 0,
            "border.width": 3,
            "border.corner_style": "rounded",
            "border.glow": false,
            "border.glow_size": 0,
            "gap.global": [
                "outer": ["top": 8, "bottom": 8, "left": 8, "right": 8],
                "inner": ["horizontal": 8, "vertical": 8],
            ],
        ]
    }

    /// The rest, which Taskbar took from Glass, the same on every
    /// screen.
    private static var taskbarFromGlass: [String: Any] {
        [
            "app_bar.active_indicator": "edge_mark",
            "kiwishelf.background_style": "plain",
            "kiwishelf.border": false,
            "kiwishelf.border_width": 1,
            "kiwishelf.dim_factor": 0.4,
            "kiwishelf.fill_fade": 100,
            "kiwishelf.font_family": "System",
            "kiwishelf.font_size": 0,
            "kiwishelf.font_weight": 400,
            "kiwishelf.glyph_size": 0,
            "kiwishelf.highlight_width": 2,
            "kiwishelf.icon_source": "app_image",
            "kiwishelf.inner_margin": 0,
            "kiwishelf.item_gap": 6,
            "kiwishelf.outer_margin": 0,
            "kiwishelf.pocket_position": 82,
            "kiwishelf.reading_contrast": 2.2,
            "kiwishelf.tint_hub_and_plates": true,
            "space_bar.active_dim_factor": 0.6,
            "space_bar.glyph_gap": 0,
        ]
    }

    /// The fill written over the old one where it stands; the
    /// envelope refuses an edit that reached another look's.
    private static func solidTaskbarText(_ text: String) -> Data? {
        let out = text.replacingOccurrences(
            of: "(\"(?:kiwishelf\\.)?fill_color\"\\s*:\\s*)"
                + "\"#(?i:2C2C2EB3)\"",
            with: "$1\"\(solidTaskbarFill)\"",
            options: .regularExpression
        )
        return out == text ? nil : Data(out.utf8)
    }
}
