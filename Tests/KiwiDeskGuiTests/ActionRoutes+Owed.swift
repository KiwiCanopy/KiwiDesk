/// The verbs still owed, and the gaps no scan reaches (#4188).
extension ActionRoutes {
    /// Every verb a `.gap` waits for and the issue that owes it; an
    /// argument an existing verb lacks follows the verb's name. The
    /// audit of 2026-12-27 filled it and it only shrinks: the change
    /// that ships a verb deletes its line.
    static let owed: [String: Int] = [
        "adopt_config": 4372,
        "app_rule.remove_tile": 4363,
        "app_rule.set_tile": 4363,
        "claim_monitor_set": 4360,
        "copy_profile": 4360,
        "export_log": 4364,
        "gesture.restore_defaults": 4363,
        "get_sync_status": 4370,
        "import_shortcuts": 4367,
        "kiwivision.rename_lens": 4362,
        "layer.add": 4367,
        "layer.delete": 4367,
        "layer.rename": 4367,
        "layer.set_icon": 4367,
        "look.apply keep_colors": 4368,
        "look.export": 4361,
        "look.import": 4361,
        "look.rename": 4361,
        "look.set_shared": 4368,
        "look.set_wallpaper": 4368,
        "move_lineup": 4362,
        "move_space": 4362,
        "open_config_issues": 4365,
        "open_settings page": 4365,
        "open_tour": 4365,
        "palette.apply": 4361,
        "palette.delete": 4361,
        "palette.export": 4361,
        "palette.import": 4361,
        "palette.rename": 4361,
        "palette.save": 4361,
        "quit_app": 4365,
        "rename_lineup": 4362,
        "rename_profile": 4360,
        "rename_space": 4362,
        "renumber_screen": 4360,
        "report_problem": 4365,
        "reset_space_overrides": 4362,
        "restore_starter": 4360,
        "set_app_appearance": 4366,
        "set_install_updates_automatically": 4366,
        "set_language": 4366,
        "set_open_at_login": 4366,
        "set_reach": 4369,
        "set_shortcut_base": 4363,
        "set_sync_folder": 4370,
        "set_sync_following": 4370,
        "shift_screens": 4366,
        "shortcut.restore_defaults": 4363,
        "shortcut.set layer": 4363,
        "start_tiling": 4188,
        "switch_layer": 4367,
        "sync_from_folder": 4370,
        "sync_from_this_mac": 4370,
        "unbind_profile_from_desktop": 4360,
        "unpin_space": 4360,
    ]

    /// Known gaps outside the three scans: a stored row or a call
    /// the patterns leave out, or an action whose verb covers more
    /// than one control.
    static let unscanned: [String: ActionRoute] = [
        "unbind a Desktop's profile": .gap("unbind_profile_from_desktop"),
        "a layer's icon": .gap("layer.set_icon"),
        "switch to a layer": .gap("switch_layer"),
        "a shortcut in any layer": .gap("shortcut.set", argument: "layer"),
        "the profiles a row applies to": .gap("set_reach"),
        "Shortcuts use": .gap("set_shortcut_base"),
        "the setup tour": .gap("open_tour"),
        "the sync status": .gap("get_sync_status"),
    ]
}
