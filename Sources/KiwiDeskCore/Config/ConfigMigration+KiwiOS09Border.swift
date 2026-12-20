import Foundation

/// KiwiOS 09's full-width shelf has no outline (#4080): settings
/// and a shared look wearing it unchanged lose theirs
/// (`KiwiOS09BorderMigrationTests`). A look saved in My looks, an
/// exported look file, and a wearer of one that credits someone are
/// the user's, and stay.
extension ConfigMigration {
    /// The formats this step introduced, per shape, spelled as
    /// history: above them an outline on KiwiOS 09 is the user's.
    static let kiwiOS09BorderProfileFormat = 51
    static let kiwiOS09BorderGuiFormat = 31
    static let kiwiOS09BorderBundleFormat = 64

    private static let kiwiOS09BorderPath = "kiwishelf.border"

    @Sendable
    static func migratingKiwiOS09Border(_ data: Data) -> Data? {
        guard belowKiwiOS09BorderFloor(data) else { return nil }
        return surgicallyApplying(
            data,
            rewriting: {
                rewritingWornLooks(
                    in: $0,
                    settings: kiwiOS09Settings,
                    look: kiwiOS09Look,
                    saved: nil
                )
            },
            editing: kiwiOS09BorderText
        )
    }

    private static func belowKiwiOS09BorderFloor(_ data: Data) -> Bool {
        guard
            let root = try? JSONSerialization.jsonObject(with: data)
                as? [String: Any]
        else { return false }
        let format = root["format"] as? Int ?? 0
        switch shape(of: root) {
        case .bundle: return format < kiwiOS09BorderBundleFormat
        case .profile: return format < kiwiOS09BorderProfileFormat
        case .gui: return format < kiwiOS09BorderGuiFormat
        case .looks, .palettes: return false
        }
    }

    /// A `TilingSettings` object. `look_origin` is there only where
    /// the pick credited someone (`ShelfLook.recordsOrigin`).
    private static func kiwiOS09Settings(
        _ settings: [String: Any]
    ) -> [String: Any]? {
        guard settings["look_origin"] == nil,
            isKiwiOS09({ lookValue(at: $0, in: settings) }),
            var shelf = settings[shelfKey] as? [String: Any]
        else { return nil }
        shelf["border"] = false
        var out = settings
        out[shelfKey] = shelf
        return out
    }

    /// The shared look's body: its flat maps.
    private static func kiwiOS09Look(
        _ look: [String: Any]
    ) -> [String: Any]? {
        guard look["origin"] == nil,
            var style = look["style"] as? [String: Any],
            let colors = look["colors"] as? [String: Any],
            isKiwiOS09({ colors[$0] ?? style[$0] })
        else { return nil }
        style[kiwiOS09BorderPath] = false
        var out = look
        out["style"] = style
        return out
    }

    /// Whether the values `read` answers are KiwiOS 09's as 6.3.0
    /// shipped it, or without its outline as this step leaves it.
    static func isKiwiOS09(
        outlined: Bool = true,
        _ read: (String) -> Any?
    ) -> Bool {
        wears(
            palette: "Clean Light",
            authored: kiwiOS09Authored.merging(
                [kiwiOS09BorderPath: outlined]
            ) { $1 },
            fromGlass: kiwiOS09FromGlass,
            read
        )
    }

    /// 6.3.0's KiwiOS 09: what `Looks/bundled.json` authored.
    private static var kiwiOS09Authored: [String: Any] {
        [
            "app_bar.edge": "top",
            "kiwishelf.background_fit": "full",
            "kiwishelf.corner_roundness": 0,
            "kiwishelf.thickness": 24,
            "kiwishelf.handle_thickness": 4,
            "kiwishelf.liquid_glass": false,
            "kiwishelf.border": true,
            "kiwishelf.border_width": 1,
            "kiwishelf.font_family": "Geneva",
            "border.sheen": 0.25,
            "border.width": 2,
            "border.corner_style": "square",
            "border.glow": false,
            "border.glow_size": 0,
            "gap.global": [
                "outer": ["top": 6, "bottom": 6, "left": 6, "right": 6],
                "inner": ["horizontal": 6, "vertical": 6],
            ],
        ]
    }

    /// The rest, which it took from Glass, the same on every screen.
    private static var kiwiOS09FromGlass: [String: Any] {
        [
            "app_bar.active_indicator": "edge_mark",
            "kiwishelf.alignment": "center",
            "kiwishelf.background_style": "plain",
            "kiwishelf.dim_factor": 0.4,
            "kiwishelf.fill_fade": 100,
            "kiwishelf.font_size": 0,
            "kiwishelf.font_weight": 400,
            "kiwishelf.glyph_size": 0,
            "kiwishelf.highlight_width": 2,
            "kiwishelf.icon_source": "app_image",
            "kiwishelf.inner_margin": 0,
            "kiwishelf.item_gap": 6,
            "kiwishelf.order": "spaces_first",
            "kiwishelf.outer_margin": 0,
            "kiwishelf.pocket_edge": "top",
            "kiwishelf.pocket_position": 82,
            "kiwishelf.reading_contrast": 2.2,
            "kiwishelf.tint_hub_and_plates": true,
            "space_bar.active_dim_factor": 0.6,
            "space_bar.active_indicator": "outline",
            "space_bar.edge": "top",
            "space_bar.glyph_gap": 0,
        ]
    }

    /// The outline turned off where it stands: the shared look's flat
    /// key, or the shelf object's own, so no other group's `border`
    /// matches. The envelope refuses an edit that reached another
    /// look's.
    private static func kiwiOS09BorderText(_ text: String) -> Data? {
        let out = text.replacingOccurrences(
            of: "(\"kiwishelf\\.border\"\\s*:\\s*"
                + "|\"kiwishelf\"\\s*:\\s*\\{[^{}]*\"border\"\\s*:\\s*)"
                + "true\\b",
            with: "$1false",
            options: .regularExpression
        )
        return out == text ? nil : Data(out.utf8)
    }
}
