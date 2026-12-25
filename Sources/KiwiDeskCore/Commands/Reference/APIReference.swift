import Foundation

/// The KiwiDesk API surface as data.
///
/// Single source of truth consumed by the Lua registration,
/// the `help`/`list_commands` command, and the did-you-mean
/// suggestions — it can never drift from the real API.
public enum APIReference {
    /// (Lua name on the KiwiDesk table, dispatcher command).
    public static let commands: [(lua: String, command: String)] =
        [
            ("focus", "focus"),
            ("swap", "swap"),
            ("swap_here", "swap_here"),
            ("focus_window", "focus_window"),
            // Bare `space` is canonical (#42): aligned with the
            // event namespace, which uses bare `space` for a
            // Space and `desktop` for macOS desktops.
            ("focus_space", "focus_space"),
            ("focus_spaces", "focus_spaces"),
            ("focus_space_back", "focus_space_back"),
            ("focus_space_forward", "focus_space_forward"),
            ("focus_space_last", "focus_space_last"),
            ("focus_space_previous", "focus_space_previous"),
            ("focus_space_next", "focus_space_next"),
            ("focus_display_last", "focus_display_last"),
            ("focus_display", "focus_display"),
            ("move_to_space", "move_to_space"),
            ("move_to_space_and_follow", "move_to_space_and_follow"),
            ("move_to_display_last", "move_to_display_last"),
            (
                "move_to_display_last_and_follow",
                "move_to_display_last_and_follow"
            ),
            ("move_to_display", "move_to_display"),
            ("move_to_display_and_follow", "move_to_display_and_follow"),
            // The Desktop twins (#884): `desktop` is macOS's,
            // matching the event namespace and the bind verb.
            ("focus_desktop", "focus_desktop"),
            ("move_to_desktop", "move_to_desktop"),
            ("move_to_desktop_and_follow", "move_to_desktop_and_follow"),
            ("move_space_to_display", "move_space_to_display"),
            ("pin_space_to_display", "pin_space_to_display"),
            ("set_display_areas", "set_display_areas"),
            ("set_display_area_name", "set_display_area_name"),
            ("create_space", "create_space"),
            ("delete_space", "delete_space"),
            ("define_lineup", "define_lineup"),
            ("delete_lineup", "delete_lineup"),
            ("new_lineup", "new_lineup"),
            ("focus_lineup", "focus_lineup"),
            ("focus_lineup_next", "focus_lineup_next"),
            ("focus_lineup_previous", "focus_lineup_previous"),
            ("focus_lineup_last", "focus_lineup_last"),
            ("focus_space_or_lineup_last", "focus_space_or_lineup_last"),
            ("make_floating", "make_floating"),
            ("make_tiled", "make_tiled"),
            ("toggle_floating", "toggle_floating"),
            ("new_window", "new_window"),
            ("close_window", "close_window"),
            ("make_sticky", "make_sticky"),
            ("make_display_sticky", "make_display_sticky"),
            ("make_unsticky", "make_unsticky"),
            ("toggle_sticky", "toggle_sticky"),
            ("toggle_display_sticky", "toggle_display_sticky"),
            ("toggle_maximized", "toggle_maximized"),
            ("toggle_tiling", "toggle_tiling"),
            ("set_tiling", "set_tiling"),
            ("pocket", "pocket"),
            ("toggle_pocket_window", "toggle_pocket_window"),
            ("pocket_app", "pocket_app"),
            ("override_sticky_reach", "override_sticky_reach"),
            ("resize", "resize"),
            ("center_floating", "center_floating"),
            ("move_floating", "move_floating"),
            ("size_floating", "size_floating"),
            ("move_to_track", "move_to_track"),
            ("focus_or_spawn", "focus_or_spawn"),
            ("focus_app_window", "focus_app_window"),
            ("focus_space_window", "focus_space_window"),
            ("spawn_new", "spawn_new"),
            ("open_in_background", "open_in_background"),
            ("gather", "gather"),
            ("move_here", "move_here"),
            ("run_shortcut", "run_shortcut"),
            ("set_mode", "set_mode"),
            ("cycle_mode", "cycle_mode"),
            ("set_mode_cycle", "set_mode_cycle"),
            ("set_gap_global", "set_gap_global"),
            ("set_gap_override", "set_gap_override"),
            ("set_min_window_size", "set_min_window_size"),
            (
                "set_min_window_size_override",
                "set_min_window_size_override"
            ),
            ("set_swap_skips_cascade", "set_swap_skips_cascade"),
            ("set_float_placement", "set_float_placement"),
            ("set_float_size", "set_float_size"),
            (
                "set_float_scale_on_display_change",
                "set_float_scale_on_display_change"
            ),
            ("set_resize_step", "set_resize_step"),
            ("reset_layout_sizing", "reset_layout_sizing"),
            ("undo_layout", "undo_layout"),
            ("redo_layout", "redo_layout"),
            (
                "set_refusal_sound",
                "set_refusal_sound"
            ),
            ("set_desktop_cue", "set_desktop_cue"),
            ("set_hyper_key", "set_hyper_key"),
            ("set_modifier_sides", "set_modifier_sides"),
            ("set_mode_cue", "set_mode_cue"),
            ("set_tiling_start_global", "set_tiling_start_global"),
            ("set_space_transition", "set_space_transition"),
            ("set_space_scroll_transition", "set_space_scroll_transition"),
            ("set_space_slide_duration", "set_space_slide_duration"),
            ("set_space_history", "set_space_history"),
            ("set_focus_wrap", "set_focus_wrap"),
            ("set_float_automatically", "set_float_automatically"),
            (
                "set_shortcut_panel_liquid_glass",
                "set_shortcut_panel_liquid_glass"
            ),
            ("set_fallback_space", "set_fallback_space"),
            ("set_space_icon", "set_space_icon"),
            (
                "set_new_window_placement_override",
                "set_new_window_placement_override"
            ),
            ("get_state", "get_state"),
            ("get_config_status", "get_config_status"),
            ("get_settings", "get_settings"),
            ("explain_window", "explain_window"),
            ("explain_app", "explain_app"),
            ("get_layout_info", "get_layout_info"),
            ("list_monitors", "list_monitors"),
            ("list_windows", "list_windows"),
            ("debug_log", "debug_log"),
            ("reload_config", "reload_config"),
            ("open_settings", "open_settings"),
            ("open_whats_new", "open_whats_new"),
            ("check_for_updates", "check_for_updates"),
            ("set_mouse_resize", "set_mouse_resize"),
            ("enable_wake_restore", "enable_wake_restore"),
            (
                "set_wake_restore_delay",
                "set_wake_restore_delay"
            ),
            ("help", "help"),
            ("list_commands", "help"),
            ("version", "version"),
            ("save_profile", "save_profile"),
            ("load_profile", "load_profile"),
            ("delete_profile", "delete_profile"),
            (
                "set_default_profile",
                "set_default_profile"
            ),
            ("list_profiles", "list_profiles"),
            ("get_profile_status", "get_profile_status"),
            ("list_monitor_sets", "list_monitor_sets"),
            ("forget_monitor_set", "forget_monitor_set"),
            (
                "bind_profile_to_desktop",
                "bind_profile_to_desktop"
            ),
        ]

    /// Layout sub-APIs exposed as global Lua tables. Keys must
    /// be fresh, valid Lua identifiers: they are interpolated
    /// bare into the typo-guard install chunk, and a name
    /// colliding with a stdlib global (`table`, `os`, …) would
    /// reuse — and metatable — that table.
    public static let namespaces: [String: [String]] = [
        "animations": [
            "set_duration", "set_scroll_duration",
            "set_on_scrolling",
            "set_on_window_resize", "set_on_window_swap",
            "set_on_relayout", "set_on_state_change",
            "set_on_expand", "set_expand_duration", "set_on_peek",
            "set_on_reveal", "set_reveal_duration",
            "set_reduce_motion",
            "set_size_policy", "set_size_rate",
        ],
        "stack": [
            "promote", "demote",
            "set_master_count", "set_master_ratio",
            "set_master_orientation",
            "set_stack_position",
            "toggle_stack_position",
            "set_new_window_placement",
            "set_fill_when_alone",
            "set_master_count_override",
            "set_master_ratio_override",
            "set_master_orientation_override",
            "set_stack_position_override",
        ],
        "bsp": [
            "set_strategy", "set_ratio_h", "set_ratio_v",
            "set_new_window_placement",
            "set_strategy_override",
            "set_ratio_h_override", "set_ratio_v_override",
        ],
        "scroll": [
            "set_slot_size", "set_anchor", "set_orientation",
            "set_new_window_placement",
            "set_fill_when_alone", "set_slot_size_override",
            "set_anchor_override", "set_orientation_override",
            "set_app_bar_visibility", "set_app_bar_active_indicator",
            "set_app_bar_title_cap",
            "set_app_bar_group_adjacent_windows",
        ],
        "space_bar": barActions + [
            "set_reserve", "set_visibility",
            "set_edge",
            "set_glyph_span", "set_glyph_gap",
            "set_group_adjacent_windows", "set_inactive_content",
            "set_item_label",
            "set_active_indicator",
            "set_active_dim_factor", "set_show_front_app",
            "set_show_lineup",
            "set_front_app_title_cap", "set_hide_empty",
            "set_sticky_badge", "set_spring_delay",
            "set_focused_item_color", "set_focused_highlight_color",
        ],
        "app_bar": barActions + [
            "set_edge", "set_reserve",
            "set_active_indicator",
            "set_title_cap",
            "set_group_adjacent_windows",
        ],
        "kiwishelf": [
            "set_alignment", "set_order", "set_minimum",
            "set_thickness", "set_outer_margin", "set_inner_margin",
            "set_background_style", "set_liquid_glass",
            "set_background_fit", "set_corner_roundness",
            "set_border", "set_border_width",
            "set_highlight_width", "set_handle_thickness",
            "set_item_gap", "set_glyph_size", "set_font_size",
            "set_font_family", "set_font_weight", "set_icon_source",
            "set_dim_factor", "set_item_color", "set_menu_bar_icon",
            "set_active_item_color", "set_highlight_color",
            "set_hover_fill_color", "set_hover_item_color",
            "set_fill_color", "set_border_color", "set_handle_color",
            "set_group_badge_color", "set_group_badge_text_color",
            "set_reveal_timeout", "set_reveal_style", "set_fill_fade",
            "set_tint_hub_and_plates", "set_reading_contrast",
            "set_pocket_edge", "set_pocket_position", "set_pocket_drag_reveal",
            "set_pocket_visibility", "set_maximized_visibility",
        ],
        "grid": [
            "set_type", "set_fill_empty_cells",
            "set_split_direction", "set_dimensions",
            "set_auto_size",
            "set_column_weight", "set_row_weight",
            "set_new_window_placement",
            "set_type_override",
            "set_fill_empty_cells_override",
            "set_split_direction_override",
            "set_dimensions_override",
            "set_auto_size_override",
            "set_column_weight_override",
            "set_row_weight_override",
        ],
        "monocle": [
            "set_orientation", "set_orientation_override",
            "set_hide_style", "set_maximize_windows",
            "set_new_window_placement", "set_app_bar_visibility",
            "set_app_bar_active_indicator", "set_app_bar_title_cap",
            "set_app_bar_group_adjacent_windows",
        ],
        "track": [
            "swap",
            "set_axis", "set_limit", "set_auto_tracks",
            "set_new_window", "set_new_window_position",
            "set_axis_override", "set_limit_override",
            "set_auto_tracks_override",
        ],
        "mouse": [
            "set_follows_focus", "set_hover_focus",
            "set_hover_focus_delay",
        ],
        "scroll_gesture": [
            "set_natural_scrolling", "set_long_swipes",
            "set_step_length",
        ],
        "gesture": ["bind", "unbind"],
        "quit": [
            "set_layout", "set_grid_target_depth",
        ],
        "drag": [
            "set_ghost_enabled", "set_drop_zone_enabled",
            "set_liquid_glass",
        ],
        "border": [
            "set_enabled", "set_width", "set_focused_color",
            "set_unfocused_enabled", "set_unfocused_color",
            "set_corner_style", "set_glow", "set_glow_size",
            "set_sheen", "set_draw_order",
            "fit_gaps",
        ],
        "sticky": [
            "set_mark", "set_color", "set_desktop_reach",
            "set_liquid_glass",
        ],
        "floating": [
            "set_mark", "set_color",
        ],
        "pocket": [
            "set_color", "toggle_list",
        ],
        "maximize": [
            "set_share", "set_anchor", "set_follow_focus",
            "set_share_override", "set_anchor_override",
        ],
        "tiling": [
            "set_start", "set_off_hides_borders", "set_off_hides_bars",
        ],
        "kiwivision": [
            "toggle", "current", "set_dim", "set_blur", "set_fade_duration",
            "set_fade_curve", "set_appearance",
            "set_clear_wallpaper", "set_clear_app", "set_never_dimmed",
            "set_maximize", "define_lens", "delete_lens",
        ],
        "kiwihub": [
            "show", "show_last_app", "set_key", "set_side",
            "set_side_order",
        ],
        "look": [
            "list", "current", "apply", "save", "delete", "show_picker",
        ],
        "app_rule": [
            "list", "set_space", "remove_space", "set_float",
            "remove_float",
        ],
        "shortcut": [
            "list", "set", "remove", "remove_sequence", "list_groups",
            "set_sequence_key", "name_sequence_key",
            "remove_sequence_key",
        ],
    ]

    /// Lua-only commands on KiwiDesk table bypassing dispatcher (#37).
    public static let luaOnly: [String] = [
        "exec", "bind", "on", "define_layer", "define_sequence",
        "switch_layer",
    ]
}
