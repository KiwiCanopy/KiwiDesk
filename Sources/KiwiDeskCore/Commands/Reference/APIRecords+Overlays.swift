import Foundation

/// Overlay and single-setting command records (#1033).
/// `sticky.set_color` / `floating.set_color` also accept an
/// empty string, clearing the mark colour — that belongs in
/// the summary, not in a new argument kind.
extension APIReference {
    static let dragRecords: [String: APIRecord] = [
        "set_ghost_enabled": APIRecord(
            "Shows or hides the ghost, a Space-switch plate at the "
                + "dragged window's home slot.",
            .boolean("enabled")
        ),
        "set_drop_zone_enabled": APIRecord(
            "Shows or hides the drop zone, a focus-colour wash over "
                + "the slot a drop would swap with.",
            .boolean("enabled")
        ),
        "set_liquid_glass": APIRecord(
            "Draws the drag ghost as macOS 26 Liquid Glass rather "
                + "than the blur material.",
            .boolean("enabled")
        ),
    ]

    static let borderRecords: [String: APIRecord] = [
        "set_enabled": APIRecord(
            "Turns the focus border on or off.",
            .boolean("enabled")
        ),
        "set_width": APIRecord(
            "Sets the focus border width in points.",
            .number("width")
        ),
        "set_focused_color": APIRecord(
            "Sets the focused window's border color.",
            .color("hex")
        ),
        "set_unfocused_enabled": APIRecord(
            "Draws a border on unfocused windows too.",
            .boolean("enabled")
        ),
        "set_unfocused_color": APIRecord(
            "Sets the unfocused windows' border color.",
            .color("hex")
        ),
        "set_corner_style": APIRecord(
            "Sets whether border corners are rounded or square.",
            .choice("style", BorderStyle.CornerStyle.self)
        ),
        "set_glow": APIRecord(
            "Wraps the focused border in a soft colored bloom.",
            .boolean("enabled")
        ),
        "set_sheen": APIRecord(
            "Lightens (to 1) or darkens (to -1) the top of the "
                + "border, highlight and drag borders; 0 is off.",
            .number("strength")
        ),
        "set_glow_size": APIRecord(
            "Sets the glow blur radius in points; 0 is "
                + "automatic.",
            .number("size")
        ),
        "set_draw_order": APIRecord(
            "Sets whether the border stacks behind or in front of "
                + "windows.",
            .choice("order", BorderStyle.DrawOrder.self)
        ),
        "fit_gaps": APIRecord(
            "Sizes layout gaps to clear the border, plus "
                + "optional whitespace.",
            .number("remaining", optional: true)
        ),
    ]

    static let stickyRecords: [String: APIRecord] = [
        "set_mark": APIRecord(
            "Shows or hides the on-window sticky mark.",
            .boolean("enabled")
        ),
        "set_color": APIRecord(
            "Sets the sticky mark's color; an empty string is "
                + "automatic.",
            .color("hex")
        ),
        "set_desktop_reach": APIRecord(
            "Carries sticky windows with each macOS Desktop switch, "
                + "off by default.",
            .boolean("enabled")
        ),
        "set_liquid_glass": APIRecord(
            "Draws the sticky mark as macOS 26 Liquid Glass, "
                + "tinted by its color.",
            .boolean("enabled")
        ),
    ]

    static let maximizeRecords: [String: APIRecord] = [
        "set_share": APIRecord(
            "Sets a Maximize Height or Width's share, 0.1 to 1 or a "
                + "\"NNNpt\" length, per screen shape.",
            .choice("axis", MaximizeAxis.self),
            .number("share"),
            .choice("shape", ScreenShape.self, optional: true)
        ),
        "set_anchor": APIRecord(
            "Sets where a Maximize Height or Width grows from, "
                + "per screen shape.",
            .choice("anchor", MaximizeAnchor.self),
            .choice("shape", ScreenShape.self, optional: true)
        ),
        "set_follow_focus": APIRecord(
            "Makes a new Maximize move to the tiled window focus lands "
                + "on instead of ending.",
            .boolean("enabled")
        ),
        "set_share_override": APIRecord(
            "Sets one Space's own Maximize Height or Width share or "
                + "\"NNNpt\" length; nil clears.",
            .space("space"),
            .choice("axis", MaximizeAxis.self),
            .number("share", optional: true)
        ),
        "set_anchor_override": APIRecord(
            "Sets where a Maximize Height or Width grows from in one "
                + "Space; nil clears.",
            .space("space"),
            .choice("anchor", MaximizeAnchor.self, optional: true)
        ),
    ]

    static let tilingRecords: [String: APIRecord] = [
        "set_start": APIRecord(
            "Sets whether the profile's Spaces, or one Space, start "
                + "tiled; nil follows the level above.",
            .boolean("enabled", optional: true),
            .space("space", optional: true)
        ),
        "set_off_hides_borders": APIRecord(
            "Sets whether a Space with tiling off hides the focus "
                + "border.",
            .boolean("enabled"),
            .choice("reach", SettingReach.self, optional: true)
        ),
        "set_off_hides_bars": APIRecord(
            "Sets whether a Space with tiling off hides the bars.",
            .boolean("enabled"),
            .choice("reach", SettingReach.self, optional: true)
        ),
    ]

    static let floatingRecords: [String: APIRecord] = [
        "set_mark": APIRecord(
            "Shows or hides the on-window mark on windows set "
                + "floating.",
            .boolean("enabled")
        ),
        "set_color": APIRecord(
            "Sets the floating mark and badge color; empty is "
                + "automatic.",
            .color("hex")
        ),
    ]

    static let pocketRecords: [String: APIRecord] = [
        "set_color": APIRecord(
            "Sets the pocket mark's color; empty is automatic.",
            .color("hex")
        ),
        "toggle_list": APIRecord(
            "Opens the pocket's list on the active Space's screen to "
                + "pick a window by keyboard, or closes it."
        ),
    ]

    static let mouseRecords: [String: APIRecord] = [
        "set_follows_focus": APIRecord(
            "Warps the mouse pointer to the center of the "
                + "focused window.",
            .boolean("enabled")
        ),
        "set_hover_focus": APIRecord(
            "Focuses and raises the window the mouse pointer comes "
                + "to rest on.",
            .boolean("enabled")
        ),
        "set_hover_focus_delay": APIRecord(
            "Sets how long the pointer rests before hover focus acts, "
                + "in milliseconds.",
            .integer("milliseconds")
        ),
    ]

    static let scrollGestureRecords: [String: APIRecord] = [
        "set_long_swipes": APIRecord(
            "Lets a long trackpad swipe move one more window every "
                + "step length of finger travel.",
            .boolean("enabled"),
            .choice("reach", SettingReach.self, optional: true)
        ),
        "set_step_length": APIRecord(
            "Sets the finger travel, in mm, per extra window of a "
                + "long swipe.",
            .number("mm")
        ),
        "set_natural_scrolling": APIRecord(
            "Sets Natural scrolling for scroll gestures: on, off or "
                + "\"system\" (follow macOS).",
            .boolean("enabled"),
            .choice("input", ScrollInput.self, optional: true),
            .choice("reach", SettingReach.self, optional: true)
        ),
    ]

    static let gestureRecords: [String: APIRecord] = [
        "bind": APIRecord(
            "Binds a gesture held with keys to a family, a grab, Lua "
                + "or directions, on a layer.",
            .choice("gesture", GestureInput.self),
            .text("keys"),
            .text("action"),
            .text("layer", optional: true),
            .choice("reach", SettingReach.self, optional: true)
        ),
        "unbind": APIRecord(
            "Turns a gesture held with keys off, a default included, "
                + "on a layer.",
            .choice("gesture", GestureInput.self),
            .text("keys"),
            .text("layer", optional: true),
            .choice("reach", SettingReach.self, optional: true)
        ),
    ]

    static let quitRecords: [String: APIRecord] = [
        "set_layout": APIRecord(
            "Sets how windows are laid out when KiwiDesk quits.",
            .choice("layout", QuitLayoutStyle.self)
        ),
        "set_grid_target_depth": APIRecord(
            "Sets the quit grid's density target in windows per "
                + "cell.",
            .integer("depth")
        ),
    ]

    static let kiwivisionRecords: [String: APIRecord] = [
        "toggle": APIRecord(
            "Turns KiwiVision on or off; named, turns that lens on, "
                + "or off while it is on.",
            .text("lens", optional: true)
        ),
        "current": APIRecord(
            "Returns whether KiwiVision is on, the lens on, the settings "
                + "and every lens with its refusal."
        ),
        "define_lens": APIRecord(
            "Adds or replaces a lens: a Lua table, or a JSON object "
                + "string over the CLI.",
            .text("table")
        ),
        "delete_lens": APIRecord(
            "Removes a lens for this session; KiwiVision turns off "
                + "if it was the one on.",
            .text("lens")
        ),
        "rename_lens": APIRecord(
            "Renames a saved lens at once, with its shortcuts and the "
                + "profiles it applies to.",
            .text("lens"),
            .text("new_name")
        ),
        "set_dim": APIRecord(
            "Sets how far KiwiVision dims, in percent (0-100).",
            .number("percent")
        ),
        "set_blur": APIRecord(
            "Blurs what KiwiVision dims; on by default.",
            .boolean("enabled")
        ),
        "set_fade_duration": APIRecord(
            "Sets how long the window focus leaves takes into the "
                + "dim and blur, in ms "
                + "(\(AppWideSettings.visionFadeBand); 0 is instant).",
            .number("ms")
        ),
        "set_fade_curve": APIRecord(
            "Sets the curve of that fade; ease_out by default.",
            .choice("curve", VisionFadeCurve.self)
        ),
        "set_appearance": APIRecord(
            "Sets the system appearance KiwiVision switches to "
                + "while on; unchanged by default.",
            .choice("appearance", VisionAppearance.self)
        ),
        "set_clear_wallpaper": APIRecord(
            "Leaves the wallpaper clear so KiwiVision dims only the "
                + "windows; off by default.",
            .boolean("enabled")
        ),
        "set_never_dimmed": APIRecord(
            "Replaces the never-dimmed apps: bundle ids or process "
                + "names, one or more; none clears it.",
            .text("app", optional: true)
        ),
        "set_clear_app": APIRecord(
            "Keeps every window of the focused app clear, not only "
                + "the focused one; off by default.",
            .boolean("enabled")
        ),
        "set_maximize": APIRecord(
            "Makes the focused window fill the screen, its height or "
                + "its width while KiwiVision is on.",
            .choice("fill", VisionMaximize.self)
        ),
    ]

    static let kiwihubRecords: [String: APIRecord] = [
        "show": APIRecord(
            "Opens KiwiHub on a side, switches it there, or closes "
                + "it if that side is open.",
            .choice("side", KiwiHubSide.self)
        ),
        "show_last_app": APIRecord(
            "Opens the window switcher on the app used last, or steps "
                + "it to the next app while it is up."
        ),
        "set_key": APIRecord(
            "Sets a second chord for a KiwiHub key (it also scrolls the "
                + "sequence panel); no chord clears it.",
            .choice("key", KiwiHubKey.self),
            .text("combo", optional: true)
        ),
        "set_side": APIRecord(
            "Turns a KiwiHub side on or off; one always stays on, and "
                + "clipboard has its own switch.",
            .choice("side", KiwiHubSide.self),
            .boolean("enabled")
        ),
        "set_side_order": APIRecord(
            "Sets the order of KiwiHub's sides: a table, or one per "
                + "argument; no side restores the default.",
            .choice("sides", KiwiHubSide.self, optional: true)
        ),
    ]
}
