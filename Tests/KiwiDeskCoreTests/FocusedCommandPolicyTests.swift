import Testing

@testable import KiwiDeskCore

/// Parity for the focused-command classification (#292): every
/// dispatchable command must be either an implicit-focused command
/// (guarded by the foreground preflight) or a recognized
/// unrestricted one. A new command that is neither fails this
/// suite, forcing an explicit decision instead of silently
/// slipping past the guard.
@Suite("Focused-command policy parity")
struct FocusedCommandPolicyTests {
    /// Unrestricted commands that are not setters: reads, spawns,
    /// profile ops, `focus_space`, the stream `subscribe`, and the
    /// one non-`set_` namespaced action (`border.fit_gaps`). Every
    /// other unrestricted command is a setter caught by the pattern
    /// below, so this list stays small.
    private let allowedNonSetters: Set<String> = [
        "focus_space",
        "focus_spaces",
        "focus_desktop",
        // Switch a Space on the focused window's screen (#1655),
        // moving no window — focus_space's class.
        "focus_space_previous",
        "focus_space_next",
        "focus_space_back",
        "focus_space_forward",
        "focus_space_last",
        "focus_space_temporary",
        // Switch the focused screen (#2512), moving no window.
        "focus_display_last",
        "focus_display",
        // Act on a named space + display, not the focused window,
        // so they skip the foreground preflight (like focus_space).
        "move_space_to_display",
        "pin_space_to_display",
        "unpin_space",
        "renumber_screen",
        // Rename, move or reset by name, never the focused window's
        // Space (#4362).
        "rename_space",
        "move_space",
        "rename_lineup",
        "move_lineup",
        "reset_space_overrides",
        "create_space",
        "new_space",
        "delete_space",
        // Session declarations, moving no window (#3821).
        "define_lineup",
        "delete_lineup",
        // Makes and shows Spaces (#4234), moving no window.
        "new_lineup",
        // Show a lineup's Spaces (#3821), focus_spaces' class.
        "focus_lineup",
        "focus_lineup_next",
        "focus_lineup_previous",
        "focus_lineup_last",
        "focus_space_or_lineup_last",
        "focus_space_and_show_lineup",
        "focus_or_spawn",
        // Steps focus_or_spawn's own cycle, which asks the OS
        // for the frontmost app itself (#1785), moving no
        // window (#3131).
        "focus_app_window",
        "spawn_new",
        // Opens an app behind the focus (#3141), moving no window.
        "open_in_background",
        // Runs an Apple Shortcut by name (#3526), naming no window.
        "run_shortcut",
        // Re-lays the focused Space out, like set_mode without a
        // Space, moving no window between Spaces (#453).
        "cycle_mode",
        // Turns the focused Space's tiling off and on, moving no
        // window between Spaces (#3008).
        "toggle_tiling",
        // Names an app, never the focused window (#1510).
        "gather",
        // An app's own Pocket key acts on its app (#2612 ▸ 6).
        "pocket_app",
        // Names an app too: one of its windows, never the focus
        // (#1513).
        "move_here",
        // Dims every screen around the focus, moving no window
        // (#2103).
        "kiwivision.toggle",
        "kiwivision.define_lens",
        "kiwivision.delete_lens",
        "kiwivision.rename_lens",
        // Opens a KiwiHub side, moving no window (#2265); a focus
        // command here would refuse ⌃⌥J/K/L under an ignored panel.
        "kiwihub.show",
        "kiwihub.show_last_app",
        "kiwihub.remove_window_rule",
        // The clipboard history, which names no window (#4167).
        "clipboard.switch_history",
        "clipboard.clear_history",
        "clipboard.use_default_settings",
        "clipboard.retry",
        "clipboard.current",
        // Opens the Settings window, moving no window (#4184).
        "open_settings",
        // KiwiDesk's own windows, the report form and the quit
        // (#4365).
        "open_config_issues",
        "open_tour",
        "report_problem",
        "quit_kiwidesk",
        // Name an app, or a minimized window (#4528).
        "quit_app",
        "hide_app",
        "unhide_app",
        "unminimize_window",
        // Moves the Mac's screens, never a window by name (#4366).
        "shift_screens",
        // Copy configuration files, naming no window (#4370).
        "sync_from_this_mac",
        "sync_from_folder",
        // Rewrites the config files, touching no window (#4372).
        "adopt_config",
        // Open What's New or check for updates, moving no window
        // (#4185).
        "open_whats_new",
        "check_for_updates",
        // Reads KiwiVision's state, naming no window (#2103).
        "kiwivision.current",
        // The look library and the live look: no window is
        // named or moved between Spaces (#1685).
        "look.list",
        "look.current",
        "look.apply",
        "look.save",
        "look.rename",
        "look.export",
        "look.import",
        "look.set_wallpaper",
        "look.set_shared",
        "look.delete",
        "look.show_picker",
        "space_overview.show",
        "space_overview.open_permission",
        "shortcut.restore_defaults",
        "gesture.restore_defaults",
        "layer.add",
        "layer.rename",
        "layer.set_icon",
        "layer.delete",
        "switch_layer",
        "palette.list",
        "palette.apply",
        "palette.save",
        "palette.rename",
        "palette.delete",
        "palette.export",
        "palette.import",
        // The live app rules: no window is named or moved (#1685).
        "app_rule.list",
        "app_rule.remove_space",
        "app_rule.remove_float",
        "app_rule.remove_tile",
        // The shortcut rows, saved at once: no window moves (#1685).
        "shortcut.list",
        "shortcut.set",
        "shortcut.remove",
        "shortcut.remove_sequence",
        "shortcut.set_sequence_key",
        "shortcut.name_sequence_key",
        "shortcut.remove_sequence_key",
        "shortcut.list_groups",
        "get_state",
        "get_config_status",
        "get_sync_status",
        // Reads the live settings back, acts on no window (#2782).
        "get_settings",
        "explain_app",
        "get_layout_info",
        "list_monitors",
        // Every window's frame; reads, acts on none (#2492).
        "list_windows",
        // Names its window, never the implied focus (#2492).
        "focus_window",
        "debug_log",
        "reload_config",
        "help",
        "version",
        "save_profile",
        "load_profile",
        "delete_profile",
        "list_profiles",
        "get_profile_status",
        // Read and forget a stored screen setup, touching no
        // window (#3324).
        "list_monitor_sets",
        "forget_monitor_set",
        "bind_profile_to_desktop",
        // Write profile files or a binding, never acting on the
        // focused window (#4360).
        "rename_profile",
        "copy_profile",
        "claim_monitor_set",
        "restore_starter",
        "unbind_profile_from_desktop",
        "enable_wake_restore",
        // Acts on a Space's stored sizing, never the focused
        // window (#764).
        "reset_layout_sizing",
        // Restore the active Space's recorded arrangement, never
        // acting on the focused window (#3515).
        "undo_layout",
        "redo_layout",
        "subscribe",
        "border.fit_gaps",
        // Announces the next stop, touching no window (#930).
        "prepare_restart",
        // Reads the engine's counters, touching no window (#1508).
        "get_work_counters",
        // Reads the private paths, touching no window (#1889).
        "self_test",
        // Writes the live profile's file, touching no window
        // (#1685).
        "keep_settings",
        // Puts stored settings back live, never acting on the
        // focused window (#2411).
        "revert_settings",
        // Writes the Hyper remap record; no window (#2471).
        "take_over_hyper_remap",
        // Write or read a backup file, touching no window (#2517).
        "export_setup",
        "restore_setup",
        // Writes a log file, touching no window (#4364).
        "export_log",
        // Settings' resets, naming no window (#4186).
        "reset_all_settings",
        "discard_saved_arrangement",
        // Show or hide a hiding shelf, touching no window (#761).
        "space_bar.toggle_reveal",
        "app_bar.toggle_reveal",
        "pocket.toggle_list",
        // Flips a Space's stack side, touching no window (#2771).
        "stack.toggle_stack_position",
        // Binds or unbinds a gesture, touching no window (#3199).
        "gesture.bind",
        "gesture.unbind",
    ]

    /// A command that does not act on the implicit focused window:
    /// a setter (`set_*` / `*.set_*`) or a recognized non-setter.
    /// This treats the `set_` spelling as unrestricted, so the
    /// exhaustiveness net below only forces enrollment for
    /// *non-setter* new commands — focused commands must never be
    /// named `set_*` (invariant documented on
    /// `FocusedCommandPolicy.focusedCommands`; `disjoint` catches
    /// an enrolled violation).
    private func isUnrestricted(_ command: String) -> Bool {
        command.hasPrefix("set_")
            || command.contains(".set_")
            || allowedNonSetters.contains(command)
    }

    @Test("Every dispatchable command is classified")
    func exhaustive() {
        let unclassified = APIReference.dispatchable.filter {
            !FocusedCommandPolicy.isFocused($0)
                && !isUnrestricted($0)
        }
        let hint = Comment(
            rawValue: "uncategorized commands (classify each in "
                + "FocusedCommandPolicy or the allow list): "
                + "\(unclassified)"
        )
        #expect(unclassified.isEmpty, hint)
    }

    @Test("Focused commands are all real dispatchable commands")
    func focusedAreDispatchable() {
        let dispatchable = Set(APIReference.dispatchable)
        for command in FocusedCommandPolicy.focusedCommands {
            #expect(
                dispatchable.contains(command),
                Comment(
                    rawValue:
                        "\(command) is not a dispatchable command"
                )
            )
        }
    }

    @Test("Focused and unrestricted classifications are disjoint")
    func disjoint() {
        for command in FocusedCommandPolicy.focusedCommands {
            #expect(
                !isUnrestricted(command),
                Comment(
                    rawValue: "\(command) is classified both "
                        + "focused and unrestricted"
                )
            )
        }
    }

    @Test("The raise-flight exemption is a set of focused verbs")
    func raiseFlightExemptIsFocused() {
        #expect(
            FocusedCommandPolicy.raiseFlightExempt.isSubset(
                of: FocusedCommandPolicy.focusedCommands
            )
        )
    }
}
