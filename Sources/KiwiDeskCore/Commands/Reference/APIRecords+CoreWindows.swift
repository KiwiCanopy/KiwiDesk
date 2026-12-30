import Foundation

/// Window, Space, and Desktop movement command records (#1033).
/// The three Desktop verbs are the `.desktop` argument's only
/// home, and why that kind exists: a Desktop number is Mission
/// Control's, counted globally across screens, while a Space
/// id is KiwiDesk's own string (#884/#888).
extension APIReference {
    static let coreWindowRecords: [String: APIRecord] = [
        "focus": APIRecord(
            "Moves keyboard focus to the neighboring window.",
            .choice("direction", Direction.self)
        ),
        "focus_window": APIRecord(
            "Focuses a window by id, switching to its Space "
                + "where another Space holds it.",
            .window("window")
        ),
        "swap": APIRecord(
            "Swaps the focused or named window with a neighbor; "
                + "ids in place of direction swap two windows.",
            .choice("direction", Direction.self),
            .window("window", optional: true)
        ),
        "swap_here": APIRecord(
            "Brings the window an id names into your slot and "
                + "focuses it; yours takes its place.",
            .integer("window")
        ),
        "focus_space": APIRecord(
            "Switches to a Space, hiding the current Space's "
                + "windows.",
            .space("space")
        ),
        "focus_spaces": APIRecord(
            "Shows one Space per area at once: a table and the Space "
                + "to focus, or one Space per argument.",
            .space("spaces")
        ),
        "focus_space_back": APIRecord(
            "Goes back to the Space shown before, along the "
                + "history space_history names."
        ),
        "focus_space_forward": APIRecord(
            "Goes forward again along the Space history, after "
                + "focus_space_back."
        ),
        "focus_space_last": APIRecord(
            "Goes to the Space you were on before, like Cmd-Tab for "
                + "Spaces; repeated, it toggles between two."
        ),
        "focus_space_previous": APIRecord(
            "Switches to the previous Space in the focused "
                + "screen's order, stopping at the first."
        ),
        "focus_space_next": APIRecord(
            "Switches to the next Space in the focused screen's "
                + "order, stopping at the last."
        ),
        "focus_display_last": APIRecord(
            "Goes to the screen you were on before, like Cmd-Tab for "
                + "screens."
        ),
        "focus_display": APIRecord(
            "Goes to the nearest screen in a direction, stopping at "
                + "the last.",
            .choice("direction", Direction.self)
        ),
        "move_to_space": APIRecord(
            "Moves the focused window, or the one a window id "
                + "names, to a Space without following it.",
            .space("space"),
            .window("window", optional: true)
        ),
        "move_to_space_and_follow": APIRecord(
            "Moves the focused window, or the one a window id "
                + "names, to a Space and switches to it.",
            .space("space"),
            .window("window", optional: true)
        ),
        "move_to_display_last": APIRecord(
            "Moves the focused window to the screen you were on "
                + "before, without following it."
        ),
        "move_to_display_last_and_follow": APIRecord(
            "Moves the focused window to the screen you were on "
                + "before and follows it."
        ),
        "move_to_display": APIRecord(
            "Moves the focused window to the nearest screen in a "
                + "direction, without following it.",
            .choice("direction", Direction.self)
        ),
        "move_to_display_and_follow": APIRecord(
            "Moves the focused window to the nearest screen in a "
                + "direction and follows it.",
            .choice("direction", Direction.self)
        ),
        "focus_desktop": APIRecord(
            "Switches to a macOS Desktop, exactly as a swipe "
                + "would.",
            .desktop("desktop")
        ),
        "move_to_desktop": APIRecord(
            "Moves the focused or named window to a macOS "
                + "Desktop, and into a Space when one is named.",
            .desktop("desktop"),
            .space("space", optional: true),
            .window("window", optional: true)
        ),
        "move_to_desktop_and_follow": APIRecord(
            "Moves the focused or named window to a macOS "
                + "Desktop, into a Space if named, and follows it.",
            .desktop("desktop"),
            .space("space", optional: true),
            .window("window", optional: true)
        ),
        "move_space_to_display": APIRecord(
            "Moves a Space to another screen, named by number, "
                + "fingerprint or name, and shows it there.",
            .space("space"),
            .text("display")
        ),
        "pin_space_to_display": APIRecord(
            "Pins a Space to a screen, named by number, "
                + "fingerprint or name.",
            .space("space"),
            .text("display")
        ),
        "unpin_space": APIRecord(
            "Takes a Space's screen pin away, so it follows the main "
                + "screen.",
            .space("space")
        ),
        KiwiCore.renumberScreenCommand: APIRecord(
            "Gives a connected screen another Screen number; the "
                + "screen that holds it swaps.",
            .text("display"),
            .integer("number")
        ),
        "set_display_areas": APIRecord(
            "Splits a screen into areas of these point sizes, whole "
                + "with none; a list of rects works too.",
            .text("display"),
            .choice("direction", ScreenAreaCut.Axis.self, optional: true),
            .integer("sizes", optional: true)
        ),
        "set_display_area_name": APIRecord(
            "Names a screen area, by its key from list_monitors; an "
                + "empty name clears it.",
            .text("area"),
            .text("name")
        ),
        "create_space": APIRecord(
            "Makes a Space; temporary unless scope is profile, "
                + "which may take the optional mode's place.",
            .space("space"),
            .choice("mode", LayoutMode.self, optional: true),
            .choice("scope", SpaceScope.self, optional: true)
        ),
        "delete_space": APIRecord(
            "Removes a Space after rehoming its windows; scope "
                + "profile removes it from the profile too.",
            .space("space"),
            .choice("scope", SpaceScope.self, optional: true)
        ),
        "make_floating": APIRecord(
            "Marks the focused window, or the one a window id "
                + "names, as floating above the tiles.",
            .window("window", optional: true)
        ),
        "make_tiled": APIRecord(
            "Tiles the focused or named window, a float rule's "
                + "too; refused where detection floats it.",
            .window("window", optional: true)
        ),
        "toggle_floating": APIRecord(
            "Flips the focused or named window between floating "
                + "and tiled, refused as make_tiled is.",
            .window("window", optional: true)
        ),
        "new_window": APIRecord(
            "Asks the focused or named window's app for a new "
                + "window; success means asked.",
            .window("window", optional: true)
        ),
        "close_window": APIRecord(
            "Presses the focused or named window's close "
                + "button; success means asked.",
            .window("window", optional: true)
        ),
        "make_sticky": APIRecord(
            "Marks the focused window globally sticky across all "
                + "screens."
        ),
        "make_display_sticky": APIRecord(
            "Marks the focused window sticky to its home screen."
        ),
        "make_unsticky": APIRecord(
            "Clears the focused window's sticky state."
        ),
        "toggle_sticky": APIRecord(
            "Flips the focused window between globally sticky and "
                + "off."
        ),
        "toggle_display_sticky": APIRecord(
            "Flips the focused window between screen-sticky and "
                + "off."
        ),
        "toggle_tiling": APIRecord(
            "Turns a Space's tiling off or back on, the active "
                + "Space's when none is named.",
            .space("space", optional: true)
        ),
        "set_tiling": APIRecord(
            "Turns a Space's tiling on or off for this session, the "
                + "active Space's when none is named.",
            .boolean("enabled"),
            .space("space", optional: true)
        ),
        "toggle_maximized": APIRecord(
            "Maximizes the focused window, or one axis at a share or "
                + "\"NNNpt\", until toggled or refocused.",
            .choice("axis", MaximizeAxis.self, optional: true),
            .number("share", optional: true),
            .choice("anchor", MaximizeAnchor.self, optional: true)
        ),
        "pocket": APIRecord(
            "Pockets or takes out the next pocket window, or "
                + "pockets the window an id names.",
            .window("window", optional: true)
        ),
        "toggle_pocket_window": APIRecord(
            "Marks the focused or named window as the pocket window, "
                + "floating it, or unmarks it, tiling it.",
            .window("window", optional: true)
        ),
        "pocket_app": APIRecord(
            "Takes an app's own pocket window out or puts it away, "
                + "or opens a new window of the app there.",
            .text("bundle_id")
        ),
        "override_sticky_reach": APIRecord(
            "Overrides Desktop reach for the focused sticky "
                + "window; auto follows sticky.set_desktop_reach.",
            .choice("state", StickyReachOverride.self)
        ),
        "resize": APIRecord(
            "Resizes the focused window along the x or y axis.",
            .text("axis"),
            .number("delta")
        ),
        "center_floating": APIRecord(
            "Moves the focused floating window to the middle of "
                + "its screen, clear of the bars, at its size."
        ),
        "size_floating": APIRecord(
            "Sizes the focused floating window about its centre: "
                + "width and height, or neither.",
            .number("width", optional: true),
            .number("height", optional: true)
        ),
        "move_floating": APIRecord(
            "Moves the focused floating window along x or y by "
                + "a delta in points, positive y moving down.",
            .text("axis"),
            .number("delta")
        ),
        "move_to_track": APIRecord(
            "Moves the focused window one track along; takes "
                + "prev or next.",
            .text("direction")
        ),
        "focus_or_spawn": APIRecord(
            "Focuses an app's window, or launches a new instance.",
            .text("bundle_id")
        ),
        "open_in_background": APIRecord(
            "Opens an app without taking focus, in a Space or on a "
                + "Desktop you name, or where you are.",
            .text("bundle_id"),
            .space("space", optional: true),
            .desktop("desktop", optional: true)
        ),
        "focus_app_window": APIRecord(
            "Focuses the focused app's next or previous window, on "
                + "any Space, screen or Desktop.",
            .choice("direction", ModeCycleDirection.self)
        ),
        "focus_space_window": APIRecord(
            "Focuses the Space's next or previous window, along the "
                + "row on Scrolling and Monocle.",
            .choice("direction", ModeCycleDirection.self)
        ),
        "spawn_new": APIRecord(
            "Launches a new instance of an app by bundle "
                + "identifier.",
            .text("bundle_id")
        ),
        "cycle_mode": APIRecord(
            "Moves the focused Space to the next layout in the cycle "
                + "list, or the previous one.",
            .choice(
                "direction",
                ModeCycleDirection.self,
                optional: true
            )
        ),
        "set_mode_cycle": APIRecord(
            "Sets the cycle_mode layouts in order, each once: a "
                + "table, or one per argument.",
            .choice("layouts", LayoutMode.self),
            .choice("reach", SettingReach.self, optional: true)
        ),
        "gather": APIRecord(
            "Moves every window of an app into the Space you are "
                + "on; windows on other Desktops stay there.",
            .text("bundle_id")
        ),
        "run_shortcut": APIRecord(
            "Runs one of your Apple Shortcuts by its name in the "
                + "Shortcuts app.",
            .text("name")
        ),
        "move_here": APIRecord(
            "Moves an app's most recently focused window into the "
                + "Space you are on, or opens the app.",
            .text("bundle_id"),
            .text("title", optional: true)
        ),
        "set_mode": APIRecord(
            "Sets a Space's layout mode; omit the Space to set "
                + "the active one.",
            .space("space"),
            .choice("mode", LayoutMode.self)
        ),
        "set_fallback_space": APIRecord(
            "Sets where windows land when a profile drops their "
                + "Space.",
            .space("space")
        ),
        "set_space_icon": APIRecord(
            "Sets a Space's recognition icon; an empty string "
                + "clears it.",
            .space("space"),
            .text("icon")
        ),
    ]
}
