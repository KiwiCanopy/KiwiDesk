import Foundation
import Testing

@testable import KiwiDeskCore

/// The KiwiDesk-Looks gallery validates every submitted look file
/// against its own copy of the look vocabulary, `schema/keys.json`,
/// and refuses a format, key or colour it does not list. These
/// frozen copies of that vocabulary red a change to it, which owes
/// that repo a matching `keys.json` (gui.md ▸ the gallery). It trades
/// what it cannot see: a value's range or enum cases, which the
/// gallery lists too and only review checks.
@Suite("Look gallery contract")
struct LookGalleryContractTests {
    static let move =
        "the look vocabulary moved: update KiwiCanopy/KiwiDesk-Looks "
        + "schema/keys.json (and lookcheck.py) in step, then this pin"

    @Test("the look format is the gallery's")
    func format() {
        #expect(LookDocument.currentFormat == 6, Comment(rawValue: Self.move))
    }

    @Test("the style paths are the gallery's")
    func stylePaths() {
        #expect(
            LookKeys.all.sorted() == Self.style,
            Comment(rawValue: Self.move)
        )
    }

    @Test("the colour paths are the gallery's")
    func colourPaths() {
        #expect(
            ColorPaletteKeys.all.sorted() == Self.colors,
            Comment(rawValue: Self.move)
        )
        let automatic = ColorPaletteKeys.all.filter {
            ColorPaletteKeys.allowsAutomatic($0)
        }
        #expect(
            automatic.sorted() == Self.automatic,
            Comment(rawValue: Self.move)
        )
    }

    /// Every key an exported file can carry, each field set: the
    /// gallery refuses an unknown one (`LOOK_KEYS`, `LOOK_BODY_KEYS`).
    @Test("the exported file's keys are the gallery's")
    func exportKeys() throws {
        let name = String(repeating: "a", count: 64) + ".png"
        let look = ShelfLook(
            name: "Dusk",
            style: [:],
            colors: [:],
            author: "Anna",
            basedOn: LookCredit(name: "Dawn", author: "Ben", id: "dawn"),
            galleryID: "dusk",
            wallpaper: .all(name)
        )
        let file = LookExport(look: look, wallpapers: [name: Data([1])])
        let data = try JSONEncoder().encode(file)
        let root = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        let body = try #require(root["look"] as? [String: Any])
        #expect(
            root.keys.sorted()
                == ["author", "based_on", "format", "look", "wallpapers"],
            Comment(rawValue: Self.move)
        )
        #expect(
            body.keys.sorted() == ["colors", "name", "style", "wallpaper"],
            Comment(rawValue: Self.move)
        )
    }

    static let style = [
        "animations.on_expand", "animations.on_peek",
        "animations.on_relayout", "animations.on_reveal",
        "animations.on_scrolling", "animations.on_state_change",
        "animations.on_window_resize", "animations.on_window_swap",
        "app_bar.active_indicator", "app_bar.edge",
        "border.corner_style", "border.glow", "border.glow_size",
        "border.sheen", "border.width", "gap.global",
        "kiwishelf.alignment", "kiwishelf.background_fit",
        "kiwishelf.background_style", "kiwishelf.border",
        "kiwishelf.border_width", "kiwishelf.corner_roundness",
        "kiwishelf.dim_factor", "kiwishelf.fill_fade",
        "kiwishelf.font_family", "kiwishelf.font_size",
        "kiwishelf.font_weight", "kiwishelf.glyph_size",
        "kiwishelf.handle_thickness", "kiwishelf.highlight_width",
        "kiwishelf.icon_source", "kiwishelf.inner_margin",
        "kiwishelf.item_gap", "kiwishelf.liquid_glass",
        "kiwishelf.order", "kiwishelf.outer_margin",
        "kiwishelf.pocket_edge", "kiwishelf.pocket_position",
        "kiwishelf.reading_contrast", "kiwishelf.thickness",
        "kiwishelf.tint_hub_and_plates",
        "space_bar.active_dim_factor", "space_bar.active_indicator",
        "space_bar.edge", "space_bar.glyph_gap",
    ]

    static let colors = [
        "border.focused_color", "border.unfocused_color",
        "floating.color", "kiwishelf.active_item_color",
        "kiwishelf.border_color", "kiwishelf.fill_color",
        "kiwishelf.group_badge_color",
        "kiwishelf.group_badge_text_color", "kiwishelf.handle_color",
        "kiwishelf.highlight_color", "kiwishelf.hover_fill_color",
        "kiwishelf.hover_item_color", "kiwishelf.item_color",
        "pocket.color", "space_bar.focused_highlight_color",
        "space_bar.focused_item_color", "sticky.color",
    ]

    /// The gallery's `automatic_colors`: those that may be "".
    static let automatic = [
        "floating.color", "kiwishelf.handle_color", "pocket.color",
        "space_bar.focused_highlight_color", "sticky.color",
    ]
}
