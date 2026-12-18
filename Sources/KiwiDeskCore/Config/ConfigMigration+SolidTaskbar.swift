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

    /// The paths, per shape.
    private static func withSolidTaskbar(_ node: Any) -> (Any, Bool) {
        guard var root = node as? [String: Any] else { return (node, false) }
        var changed = false
        func edit(
            _ key: String,
            _ body: ([String: Any]) -> [String: Any]?
        ) {
            if let object = root[key] as? [String: Any] {
                guard let out = body(object) else { return }
                root[key] = out
                changed = true
            } else if let list = root[key] as? [[String: Any]] {
                let out = list.map { body($0) }
                guard out.contains(where: { $0 != nil }) else { return }
                root[key] = zip(list, out).map { $1 ?? $0 }
                changed = true
            }
        }
        switch shape(of: root) {
        case .profile:
            edit(glassSettingsKey, solidTaskbarSettings)
        case .gui:
            edit("look", solidTaskbarLook)
        case .looks:
            edit("looks", solidTaskbarLook)
        case .bundle:
            edit("config") { solidTaskbar(in: $0, "look", solidTaskbarLook) }
            edit("profiles") {
                solidTaskbar(in: $0, glassSettingsKey, solidTaskbarSettings)
            }
            edit("looks", solidTaskbarLook)
        case .palettes:
            break
        }
        return (root, changed)
    }

    private static func solidTaskbar(
        in object: [String: Any],
        _ key: String,
        _ body: ([String: Any]) -> [String: Any]?
    ) -> [String: Any]? {
        guard let child = object[key] as? [String: Any],
            let out = body(child)
        else { return nil }
        var object = object
        object[key] = out
        return object
    }

    /// A `TilingSettings` object, its values read by dotted path.
    private static func solidTaskbarSettings(
        _ settings: [String: Any]
    ) -> [String: Any]? {
        let worn = isTaskbar { path in
            let parts = path.split(separator: ".").map(String.init)
            return (settings[parts[0]] as? [String: Any])?[parts[1]]
        }
        guard worn, var shelf = settings[shelfKey] as? [String: Any]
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
    /// shipped it. An absent colour reads the shipped one, as the
    /// decoder completes it; what Taskbar took from Glass may be
    /// absent, what it authored may not.
    private static func isTaskbar(_ read: (String) -> Any?) -> Bool {
        guard
            let slate = handleStampPalettes.first(where: {
                $0.name == "Slate"
            })?.colors
        else { return false }
        let wanted = handleStampShipped.merging(slate) { $1 }
        for (path, hex) in wanted {
            let held = read(path) as? String
            guard
                ColorPalette.sameColor(
                    hex,
                    held ?? handleStampShipped[path] ?? ""
                )
            else { return false }
        }
        for (path, value) in taskbarAuthored {
            guard let held = read(path), same(held, value) else {
                return false
            }
        }
        for (path, value) in taskbarFromGlass {
            if let held = read(path), !same(held, value) { return false }
        }
        return true
    }

    private static func same(_ held: Any, _ value: Any) -> Bool {
        (held as? NSObject)?.isEqual(value) ?? false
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
