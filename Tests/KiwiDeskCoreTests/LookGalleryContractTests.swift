import Foundation
import Testing

@testable import KiwiDeskCore

/// The KiwiDesk-Looks gallery checks each submitted look file
/// against its own copy of the look vocabulary, `schema/keys.json`,
/// and refuses what it does not list (KiwiDesk-Looks#27). Its sync
/// adds what `kiwidesk look-schema` adds on each release (#3892), so
/// these pins hold only what it cannot: the format, the exported
/// file's keys, and a FLOOR under the paths, since a path or an
/// Automatic colour that leaves strands looks the gallery holds.
/// It trades what it cannot see: a new path left off the frozen
/// lists, value ranges and enum cases (the sync's problem report),
/// and the shape inside a key — `based_on`'s fields, a wallpaper's
/// string or per-screen form.
@Suite("Look gallery contract")
struct LookGalleryContractTests {
    static let move =
        "the look vocabulary moved: update KiwiCanopy/KiwiDesk-Looks "
        + "schema/keys.json (and lookcheck.py) in step, then this pin"
    static let gone =
        "a look path left: the gallery's looks still carry it, so "
        + "retire it in KiwiCanopy/KiwiDesk-Looks (retired_style, a "
        + "lookcheck.py format gate) in step, then drop it here"

    @Test("the look format is the gallery's")
    func format() {
        #expect(LookDocument.currentFormat == 7, Comment(rawValue: Self.move))
    }

    @Test("no style path the gallery holds leaves")
    func stylePaths() {
        let all = Set(LookKeys.all)
        for path in Self.style where !all.contains(path) {
            Issue.record("\(path): \(Self.gone)")
        }
    }

    @Test("no colour or Automatic colour the gallery holds leaves")
    func colourPaths() {
        let all = Set(ColorPaletteKeys.all)
        for path in Self.colors where !all.contains(path) {
            Issue.record("\(path): \(Self.gone)")
        }
        for path in Self.automatic
        where !ColorPaletteKeys.allowsAutomatic(path) {
            Issue.record("\(path) is no longer Automatic: \(Self.gone)")
        }
    }

    /// Every key an exported file can carry: the gallery refuses an
    /// unknown one (`LOOK_KEYS`, `LOOK_BODY_KEYS`). A nil field would
    /// encode no key, so a new optional one reds until it is set.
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
        let owners: [(String, Any)] = [
            ("ShelfLook", look), ("LookExport", file),
        ]
        for (owner, value) in owners {
            for child in Mirror(reflecting: value).children
            where Self.isNil(child.value) {
                Issue.record("\(owner).\(child.label ?? "?") is unset")
            }
        }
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

    private static func isNil(_ value: Any) -> Bool {
        let mirror = Mirror(reflecting: value)
        return mirror.displayStyle == .optional && mirror.children.isEmpty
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
