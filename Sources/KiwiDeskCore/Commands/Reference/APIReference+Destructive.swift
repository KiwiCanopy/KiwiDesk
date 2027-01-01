import Foundation

/// Which commands are hard to undo (#1685). `kiwidesk mcp` reads
/// this to route them to its `run_destructive` tool, which MCP
/// clients may confirm with the user; `list_commands --json`
/// carries it as `destructive`.
extension APIReference {
    /// Qualified names of the commands that lose something a
    /// user cannot get back by running another command: a file,
    /// a window's content, or unsaved live changes.
    /// `APIDestructiveCensusTests` holds every name to a real
    /// command and every verb whose name reads destructive to
    /// this list or its ruled exemptions. Ruled out: a Desktop
    /// switch onto a bound Desktop loads its profile as a swipe
    /// does, which is the binding working; `set_default_profile`
    /// replaces only this Mac's choice, which another call
    /// restores, and writes no profile file since #3648;
    /// `keep_settings` writes values the user asked to keep, and
    /// a set and a keep put the old one back (#1685).
    public static let destructive: Set<String> = [
        "delete_space",
        "close_window",
        // An app may quit without asking about its work (#4528).
        KiwiCore.quitAppCommand,
        // The owner's ruling of 2026-12-25 marks both (#4528).
        KiwiCore.hideAppCommand,
        "delete_profile",
        // A stored screen setup leaves its profile, with its pins,
        // its bound Desktops' entries and its screens' bar edges
        // (#3324); nothing rebuilds them.
        "forget_monitor_set",
        // The claimant can learn a screen count, and the connected
        // setup ends unsaved pins and screen numbers; claiming it
        // back restores neither (#4360).
        "claim_monitor_set",
        // Rebuilds the Starter over every edit to it (#4360).
        KiwiCore.restoreStarterCommand,
        // Overwrites a saved profile of the same name.
        "save_profile",
        // Each replaces the live arrangement, dropping changes
        // nothing saved; a binding applies its profile at once
        // when the current Desktop is the one bound.
        "load_profile",
        "reload_config",
        "bind_profile_to_desktop",
        "reset_layout_sizing",
        // Every layout value of the Space's own, unsaved ones too
        // (#4362).
        "reset_space_overrides",
        // A saved look is gone; nothing brings it back (#1685).
        "look.delete",
        "palette.delete",
        // The picture a look carried goes to the Trash, and a profile
        // that shares, or every follower, loses its look (#4368).
        KiwiCore.setLookWallpaperCommand,
        KiwiCore.setLookSharedCommand,
        // Saved at once, and a shared shortcut leaves every profile
        // holding it (#1685 ▸ Ruling 6c).
        "shortcut.remove",
        // A layer's shortcuts and gestures go with it (#4367).
        KiwiCore.deleteLayerCommand,
        // Another profile's own value goes, and a profile taken off a
        // layer loses the layer (#4369).
        KiwiCore.setReachCommand,
        // Shortcuts and gestures of the user's own go, and no command
        // knows what they were (#4363).
        KiwiCore.restoreShortcutsCommand,
        KiwiCore.restoreGesturesCommand,
        // A whole key sequence, every key under its leader (#3124).
        "shortcut.remove_sequence",
        // A removed branch can hold Lua keys, descriptions and
        // groups set_sequence_key cannot rebuild (#3174, owner).
        "shortcut.remove_sequence_key",
        // Drops unsaved live changes (#2411).
        KiwiCore.revertSettingsCommand,
        ServiceManager.prepareRestartCommand,
        // The taken-over remap is cleared at quit, and the tool
        // that set it must set it again (#2471).
        KiwiCore.takeOverHyperRemapCommand,
        // Replaces every saved setting, profile, palette and look,
        // and init.lua when asked; the Trash keeps the old (#2517).
        KiwiCore.restoreSetupCommand,
        // Each overwrites whatever file is at the path it is given.
        KiwiCore.exportSetupCommand,
        KiwiCore.exportLogCommand,
        KiwiCore.exportLookCommand,
        KiwiCore.exportPaletteCommand,
        // Unsaved live changes go with the app (#4365).
        KiwiCore.quitKiwiDeskCommand,
        // No command puts macOS's arrangement back (#4366).
        KiwiCore.shiftScreensCommand,
        // Each copies files over the ones on the other side at once,
        // or starts to (#4370); following trashes nothing.
        KiwiCore.setSyncFolderCommand,
        KiwiCore.setSyncFollowingCommand,
        KiwiCore.syncFromThisMacCommand,
        KiwiCore.syncFromFolderCommand,
        // Comments the setup out of init.lua, and no command puts it
        // back (#4372).
        KiwiCore.adoptConfigCommand,
        // Replaces every setting and profile; the Trash keeps the
        // old files (#4186).
        KiwiCore.resetAllSettingsCommand,
        // The saved arrangement is gone; nothing rebuilds it (#4186).
        KiwiCore.discardSavedArrangementCommand,
        // Off deletes the clipboard history and its key, a clear its
        // items, and a shorter time or a smaller limit the items past
        // it (#4167). The defaults may be both.
        "clipboard.switch_history",
        "clipboard.clear_history",
        "clipboard.set_remove_after",
        "clipboard.set_history_limit",
        "clipboard.use_default_settings",
        // A shortcut can do anything, a file's deletion included
        // (#3526).
        "run_shortcut",
    ]

    /// True for an entry in `destructive`.
    public static func isDestructive(_ entry: APIEntry) -> Bool {
        destructive.contains(entry.qualifiedName)
    }
}
