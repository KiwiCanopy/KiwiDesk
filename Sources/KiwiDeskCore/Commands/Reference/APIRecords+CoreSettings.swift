import Foundation

/// The dispatcher verbs that tune settings, report state and
/// drive profiles (#1033).
///
/// `subscribe` lives here rather than in `commands`: it is
/// reachable over the socket but has no `KiwiDesk.subscribe`
/// on the Lua table, so `APIReference.dispatchable` inserts it
/// by hand and the census expects it here for the same reason.
extension APIReference {
    static let coreSettingRecords: [String: APIRecord] = [
        "set_gap_global": APIRecord(
            "Sets the layout gaps across all Spaces: points, "
                + "\"border\" for the focus border's width, or a "
                + "table.",
            .number("size")
        ),
        "set_gap_override": APIRecord(
            "Overrides the layout gaps for one Space: points, "
                + "\"border\" for the focus border's width, or a "
                + "table.",
            .space("space"),
            .number("size")
        ),
        "set_min_window_size": APIRecord(
            "Sets one layout's or every layout's minimum window "
                + "size; (width, layout) sets both axes.",
            .number("width"),
            .number("height", optional: true),
            .choice("layout", MinWindowSizes.Layout.self, optional: true)
        ),
        "set_min_window_size_override": APIRecord(
            "Overrides one Space's minimum window size, whatever "
                + "its layout; (space, width) sets both axes.",
            .space("space"),
            .number("width"),
            .number("height", optional: true)
        ),
        "set_swap_skips_cascade": APIRecord(
            "Sets whether swapping from a pile steps past it.",
            .boolean("enabled")
        ),
        "set_float_placement": APIRecord(
            "Sets where a window lands when toggled to floating.",
            .choice("placement", FloatPlacement.self)
        ),
        "set_float_size": APIRecord(
            "Sets the size a centred floating window takes; "
                + "width and height both, or neither to clear.",
            .number("width", optional: true),
            .number("height", optional: true)
        ),
        "set_float_scale_on_display_change": APIRecord(
            "Scales floating windows when moved across screens.",
            .boolean("enabled")
        ),
        "set_resize_step": APIRecord(
            "Sets the Grow and Shrink keyboard step size in "
                + "points.",
            .integer("points")
        ),
        "reset_layout_sizing": APIRecord(
            "Undoes manual resizes back to the profile: the active "
                + "Space, one by id, or every one with `all`.",
            .space("space", optional: true)
        ),
        "undo_layout": APIRecord(
            "Takes back the active Space's last layout change: "
                + "a swap, move, resize, layout switch or drag."
        ),
        "redo_layout": APIRecord(
            "Makes the change `undo_layout` took back again."
        ),
        "set_refusal_sound": APIRecord(
            "Also plays an alert sound whenever a blocked "
                + "keyboard action draws its refusal pill.",
            .boolean("enabled")
        ),
        "set_desktop_cue": APIRecord(
            "Shows the Desktop's number on the screen that switched "
                + "after KiwiDesk's own Desktop switch.",
            .boolean("enabled")
        ),
        "set_hyper_key": APIRecord(
            "Turns a key into the Hyper modifier for this "
                + "session, or `off`; it becomes F18 until quit.",
            .choice("key", HyperSourceKey.self)
        ),
        "set_modifier_sides": APIRecord(
            "Tells left and right modifiers apart in shortcuts, such "
                + "as rcmd+h, for this session.",
            .boolean("enabled")
        ),
        KiwiCore.setShortcutBaseCommand: APIRecord(
            "Moves the shortcuts and gestures between Control-Option "
                + "and the Hyper key; saved at once.",
            .choice("base", ShortcutBase.self)
        ),
        KiwiCore.setReachCommand: APIRecord(
            "Gives a setting or a KiwiVision lens to the listed "
                + "profiles, or to all (shared); saved at once.",
            .text("id"),
            .text("profiles")
        ),
        KiwiCore.takeOverHyperRemapCommand: APIRecord(
            "Takes over a leftover Hyper remap that matches "
                + "KiwiDesk's own; it is cleared at quit."
        ),
        KiwiCore.exportSetupCommand: APIRecord(
            "Writes a backup file, as Settings' Export… does; "
                + KiwiCore.includeInitLuaFlag + " carries init.lua too.",
            .text("path"),
            .text("flag", optional: true)
        ),
        KiwiCore.restoreSetupCommand: APIRecord(
            "Restores a backup file, as Settings' Restore… does; "
                + KiwiCore.initLuaFlag + " also takes the backup's init.lua.",
            .text("path"),
            .text("flag", optional: true)
        ),
        KiwiCore.resetAllSettingsCommand: APIRecord(
            "Resets every setting, as Settings' Reset All Settings does, "
                + "and stops sync following."
        ),
        KiwiCore.discardSavedArrangementCommand: APIRecord(
            "Forgets the saved window arrangement, as Settings' "
                + "Discard Saved Window Arrangement does."
        ),
        "set_space_transition": APIRecord(
            "Sets how a Space switch other than the scroll step shows "
                + "itself.",
            .choice("transition", SpaceTransition.self)
        ),
        "set_space_scroll_transition": APIRecord(
            "Sets how the scroll Space step shows itself, apart from "
                + "other Space switches.",
            .choice("transition", SpaceTransition.self)
        ),
        "set_space_slide_duration": APIRecord(
            "Sets the Space slide's pace in milliseconds, clamped "
                + "to its band.",
            .integer("milliseconds")
        ),
        "set_tiling_start_global": APIRecord(
            "Sets whether Spaces start with tiling on where neither "
                + "the profile nor the Space says.",
            .boolean("enabled")
        ),
        "set_mode_cue": APIRecord(
            "Shows the cycle list and the new layout on the "
                + "Space's screen after cycle_mode.",
            .boolean("enabled")
        ),
        "set_new_space_mode": APIRecord(
            "Sets the layout a Space made on the fly starts with.",
            .choice("mode", LayoutMode.self)
        ),
        "set_space_history": APIRecord(
            "Sets whether Space history is kept per screen or "
                + "across every screen.",
            .choice("kind", SpaceHistoryKind.self),
            .choice("reach", SettingReach.self, optional: true)
        ),
        "set_focus_wrap": APIRecord(
            "Sets what focus does past the last window: stop, wrap, "
                + "or go on to the next screen.",
            .choice("mode", FocusWrap.self),
            .choice("reach", SettingReach.self, optional: true)
        ),
        "set_float_automatically": APIRecord(
            "Sets whether windows that can't be resized and apps "
                + "with no Dock icon float without a rule.",
            .boolean("enabled"),
            .choice("reach", SettingReach.self, optional: true)
        ),
        "set_shortcut_panel_liquid_glass": APIRecord(
            "Lays Liquid Glass over KiwiHub, the slow-boot notice "
                + "and the Space slide's plates.",
            .boolean("enabled")
        ),
        "set_new_window_placement_override": APIRecord(
            "Overrides where new windows land for one Space.",
            .space("space"),
            .choice("placement", SpawnPlacement.self)
        ),
        "set_mouse_resize": APIRecord(
            "Sets whether mouse resizes adjust layout or snap "
                + "back.",
            .choice("mode", MouseResizeMode.self)
        ),
        "enable_wake_restore": APIRecord(
            "Enables or disables window restoration after wake.",
            .boolean("enabled")
        ),
        "set_wake_restore_delay": APIRecord(
            "Sets the delay before restoring windows after wake.",
            .integer("milliseconds")
        ),
        "get_state": APIRecord(
            "Returns a snapshot of Spaces, the screen each sits on, "
                + "and windows."
        ),
        "get_config_status": APIRecord(
            "Returns the Config Issues, the sync folder's status and "
                + "whether live previews are allowed."
        ),
        KiwiCore.getSettingsCommand: APIRecord(
            "Returns the live settings or one leaf by JSON Pointer, "
                + "as a named Space uses them.",
            .text("pointer", optional: true),
            .space("space", optional: true)
        ),
        "explain_window": APIRecord(
            "Explains why a window floats or tiles, its Space and "
                + "app rules, and what would change them.",
            .window("window", optional: true)
        ),
        "explain_app": APIRecord(
            "Explains what KiwiDesk knows of an app, by bundle id "
                + "or process name: ignores and windows.",
            .text("app")
        ),
        "get_layout_info": APIRecord(
            "Returns diagnostic info for the active Space."
        ),
        "list_monitors": APIRecord(
            "Lists connected screens with their IDs, geometry and "
                + "the Space each shows."
        ),
        "list_windows": APIRecord(
            "Lists every window's title, frame, screen, visibility "
                + "and stacking rank, or only one Space's.",
            .space("space", optional: true)
        ),
        "debug_log": APIRecord(
            "Writes a message to the unified log.",
            .text("message", optional: true)
        ),
        "reload_config": APIRecord(
            "Reloads the configuration file from disk."
        ),
        "open_settings": APIRecord(
            "Opens the Settings window and brings it to the "
                + "front, on the page given.",
            .choice("page", SettingsPage.self, optional: true)
        ),
        "open_whats_new": APIRecord(
            "Opens What's new on the release given, or the running "
                + "one.",
            .text("version", optional: true)
        ),
        "check_for_updates": APIRecord(
            "Checks for updates; installing stays in the update "
                + "window."
        ),
        "prepare_restart": APIRecord(
            "Makes the next stop an in-place restart if the service "
                + "program passes the identity check."
        ),
        "get_work_counters": APIRecord(
            "Returns the engine's work counters since the last "
                + "reset, and resets them when passed true.",
            .boolean("reset", optional: true)
        ),
        "self_test": APIRecord(
            "Reports which private fast paths this macOS still "
                + "answers, one verdict each, changing nothing."
        ),
        "help": APIRecord(
            "Describes one command, or lists the whole API "
                + "surface.",
            .text("command", optional: true)
        ),
        "version": APIRecord(
            "Returns the KiwiDesk version and commit hash."
        ),
        "subscribe": APIRecord(
            "Streams events as newline-delimited JSON; names one or "
                + "more events, or all of them.",
            .choice("event", KiwiNotification.self, optional: true)
        ),
        KiwiCore.keepSettingsCommand: APIRecord(
            "Keeps one or more leaves a change report named in the "
                + "live profile or its shared look.",
            .text("id")
        ),
        KiwiCore.revertSettingsCommand: APIRecord(
            "Puts one or more unsaved live settings leaves back "
                + "to their stored value.",
            .text("id")
        ),
    ]
}
