/// The two scanned rosters' routes (#4188): the act-word calls
/// Settings makes on its model and on Core, and the status menu's
/// selectors.
extension ActionRoutes {
    static let calls: [String: ActionRoute] =
        spacesAndScreens
        .merging(library, uniquingKeysWith: { $1 })
        .merging(app, uniquingKeysWith: { $1 })

    private static let spacesAndScreens: [String: ActionRoute] = [
        "addCycleMode": .verb("set_mode_cycle"),
        "removeCycleMode": .verb("set_mode_cycle"),
        "reorderCycle": .verb("set_mode_cycle"),
        "addLineup": .verb("define_lineup"),
        "deleteLineup": .verb("delete_lineup"),
        "moveLineup": .gap(issue: 4362, verb: "move_lineup"),
        "renameLineup": .gap(issue: 4362, verb: "rename_lineup"),
        "addSpaceToProfile": .verb("create_space"),
        "removeSpace": .verb("delete_space"),
        "moveSpace": .gap(issue: 4362, verb: "move_space"),
        "renameSpace": .gap(issue: 4362, verb: "rename_space"),
        "moveSpaceRule": .verb("app_rule.set_space"),
        "removeSpaceRule": .verb("app_rule.remove_space"),
        "evenOutAreas": .verb("set_display_areas"),
        "mergeArea": .verb("set_display_areas"),
        "mergeNeighbours": .verb("set_display_areas"),
        "splitArea": .verb("set_display_areas"),
        "renameArea": .verb("set_display_area_name"),
        "useScreenNumber": .gap(issue: 4360, verb: "renumber_screen"),
        "applyScreenShift": .gap(issue: 4366, verb: "shift_screens"),
        "applyScreenShifts": .gap(issue: 4366, verb: "shift_screens"),
        "keepArrangement": .exempt(
            .presentation,
            reason: "dismisses the offer to shift screens"
        ),
        "mergeLiveSpaces": .notAnAction(
            reason: "folds live Spaces into the draft before a save"
        ),
    ]

    private static let library: [String: ActionRoute] = [
        "applyLook": .verb("look.apply"),
        "deleteLook": .verb("look.delete"),
        "deleteUserLook": .verb("look.delete"),
        "renameLook": .gap(issue: 4361, verb: "look.rename"),
        "renameUserLook": .gap(issue: 4361, verb: "look.rename"),
        "exportLook": .gap(issue: 4361, verb: "look.export"),
        "importLook": .gap(issue: 4361, verb: "look.import"),
        "applyLookSwitch": .gap(issue: 4368, verb: "look.set_shared"),
        "chooseLookWallpaper": setsWallpaper,
        "copyLook": setsWallpaper,
        "copyLookWithCurrentWallpaper": setsWallpaper,
        "copyLookWithOwnWallpaper": setsWallpaper,
        "useCurrentWallpaper": setsWallpaper,
        "applyPalette": .gap(issue: 4361, verb: "palette.apply"),
        "deletePalette": .gap(issue: 4361, verb: "palette.delete"),
        "renamePalette": .gap(issue: 4361, verb: "palette.rename"),
        "exportPalette": .gap(issue: 4361, verb: "palette.export"),
        "importPalette": .gap(issue: 4361, verb: "palette.import"),
        "addLens": .verb("kiwivision.define_lens"),
        "deleteLens": .verb("kiwivision.delete_lens"),
        "renameLens": .gap(issue: 4362, verb: "kiwivision.rename_lens"),
        "addLayer": .gap(issue: 4367, verb: "layer.add"),
        "deleteLayer": .gap(issue: 4367, verb: "layer.delete"),
        "renameLayer": .gap(issue: 4367, verb: "layer.rename"),
        "importCurrentShortcuts": .gap(
            issue: 4367,
            verb: "import_shortcuts"
        ),
        "resetShortcutsToDefaults": .gap(
            issue: 4363,
            verb: "shortcut.restore_defaults"
        ),
        "restoreGestureDefaults": .gap(
            issue: 4363,
            verb: "gesture.restore_defaults"
        ),
        "clearShortcutsFilter": .exempt(
            .presentation,
            reason: "clears the page's search"
        ),
    ]

    private static let app: [String: ActionRoute] = [
        "deleteProfile": .verb("delete_profile"),
        "renameProfile": .gap(issue: 4360, verb: "rename_profile"),
        "copyProfile": .gap(issue: 4360, verb: "copy_profile"),
        "claimMonitorSet": .gap(issue: 4360, verb: "claim_monitor_set"),
        "claimScreenSetup": .gap(issue: 4360, verb: "claim_monitor_set"),
        "forgetMonitorSet": .verb("forget_monitor_set"),
        "restoreStarter": .gap(issue: 4360, verb: "restore_starter"),
        "keepLive": .verb("keep_settings"),
        "keepUnsavedLive": .verb("keep_settings"),
        "clearClipboard": .verb("clipboard.clear_history"),
        "reorderKiwiHubSides": .verb("kiwihub.set_side_order"),
        "discardSavedArrangement": .verb("discard_saved_arrangement"),
        "resetAllSettings": .verb("reset_all_settings"),
        "exportBackup": .verb("export_setup"),
        "restoreBackup": .verb("restore_setup"),
        "restoreSetup": .verb("restore_setup"),
        "exportLog": .gap(issue: 4364, verb: "export_log"),
        "reportProblem": .gap(issue: 4365, verb: "report_problem"),
        "chooseSyncFolder": .gap(issue: 4370, verb: "set_sync_folder"),
        "followSyncFolder": .gap(issue: 4370, verb: "set_sync_following"),
        "keepFoldersSetup": .gap(issue: 4370, verb: "sync_from_folder"),
        "keepThisMacsSetup": .gap(issue: 4370, verb: "sync_from_this_mac"),
        "follow": .exempt(
            .presentation,
            reason: "shows a What's new row's control"
        ),
        "discardDialogDismissed": .notAnAction(
            reason: "hears its dialog close"
        ),
        "followStatus": .notAnAction(reason: "reads a row's status words"),
        "restoreChoices": .notAnAction(
            reason: "reads how a backup may be restored"
        ),
    ]

    static let statusMenu: [String: ActionRoute] = [
        "openDashboard": .verb("open_settings"),
        "showWhatsNew": .verb("open_whats_new"),
        "openUpdate": .verb("check_for_updates"),
        "openDesktopOverview": .verb("kiwihub.show"),
        "toggleTilingFromMenu": .verb("toggle_tiling"),
        "terminate": .gap(issue: 4365, verb: "quit_app"),
        "showConfigIssues": .gap(issue: 4365, verb: "open_config_issues"),
        "showSyncStatus": .gap(
            issue: 4365,
            verb: "open_settings",
            argument: "page"
        ),
        // Waits for the owner: the press is the user's consent (#4188).
        "startTiling": .gap(issue: 4188, verb: "start_tiling"),
        "showAccessibilityHelp": .exempt(
            .outsideConsent,
            reason: "leads to macOS's Accessibility grant"
        ),
        "pressed": .notAnAction(reason: "the icon's own press"),
    ]
}
