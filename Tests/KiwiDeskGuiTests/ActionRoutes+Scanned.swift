/// The two scanned rosters' routes (#4188): the act-word calls
/// Settings makes on its model and on Core, and the status menu's
/// selectors.
extension ActionRoutes {
    static let calls: [String: ActionRoute] =
        spacesAndScreens
        .merging(library, uniquingKeysWith: { $1 })
        .merging(app, uniquingKeysWith: { $1 })
        .merging(notActions, uniquingKeysWith: { $1 })

    private static let spacesAndScreens: [String: ActionRoute] = [
        "addCycleMode": .verb("set_mode_cycle"),
        "removeCycleMode": .verb("set_mode_cycle"),
        "reorderCycle": .verb("set_mode_cycle"),
        "stepCycleMode": .verb("set_mode_cycle"),
        "addLineup": .verb("define_lineup"),
        "deleteLineup": .verb("delete_lineup"),
        "moveLineup": .verb("move_lineup"),
        "renameLineup": .verb("rename_lineup"),
        "addSpaceToProfile": .verb("create_space"),
        "removeSpace": .verb("delete_space"),
        "moveSpace": .verb("move_space"),
        "renameSpace": .verb("rename_space"),
        "moveSpaceRule": .verb("app_rule.set_space"),
        "removeSpaceRule": .verb("app_rule.remove_space"),
        "evenOutAreas": .verb("set_display_areas"),
        "mergeArea": .verb("set_display_areas"),
        "splitArea": .verb("set_display_areas"),
        "renameArea": .verb("set_display_area_name"),
        "useScreenNumber": .verb("renumber_screen"),
        "applyScreenShift": .verb("shift_screens"),
        "keepArrangement": .exempt(
            .presentation,
            reason: "dismisses the offer to shift screens"
        ),
    ]

    private static let library: [String: ActionRoute] = [
        "applyLook": .verb("look.apply"),
        "deleteLook": .verb("look.delete"),
        "deleteUserLook": .verb("look.delete"),
        "renameLook": .verb("look.rename"),
        "renameUserLook": .verb("look.rename"),
        "exportLook": .verb("look.export"),
        "importLook": .verb("look.import"),
        "applyLookSwitch": .verb("look.set_shared"),
        "chooseLookWallpaper": setsWallpaper,
        "copyLook": setsWallpaper,
        "copyLookWithCurrentWallpaper": setsWallpaper,
        "copyLookWithOwnWallpaper": setsWallpaper,
        "useCurrentWallpaper": setsWallpaper,
        "paintColors": .verb("look.apply"),
        "applyPalette": .verb("palette.apply"),
        "deletePalette": .verb("palette.delete"),
        "renamePalette": .verb("palette.rename"),
        "exportPalette": .verb("palette.export"),
        "importPalette": .verb("palette.import"),
        "addLens": .verb("kiwivision.define_lens"),
        "deleteLens": .verb("kiwivision.delete_lens"),
        "renameLens": .verb("kiwivision.rename_lens"),
        "addLayer": .verb("layer.add"),
        "deleteLayer": .verb("layer.delete"),
        "renameLayer": .verb("layer.rename"),
        "resetShortcutsToDefaults": .verb("shortcut.restore_defaults"),
        "restoreGestureDefaults": .verb("gesture.restore_defaults"),
        "clearShortcutsFilter": .exempt(
            .presentation,
            reason: "clears the page's search"
        ),
    ]

    private static let app: [String: ActionRoute] = [
        "adoptIntoGui": .verb("adopt_config"),
        "adoptConfigIntoGui": .verb("adopt_config"),
        "loadConfig": .verb("reload_config"),
        "loadProfile": .verb("load_profile"),
        "deleteProfile": .verb("delete_profile"),
        "renameProfile": .verb("rename_profile"),
        "copyProfile": .verb("copy_profile"),
        "claimMonitorSet": .verb("claim_monitor_set"),
        "claimScreenSetup": .verb("claim_monitor_set"),
        "forgetMonitorSet": .verb("forget_monitor_set"),
        "restoreStarter": .verb("restore_starter"),
        "keepLive": .verb("keep_settings"),
        "keepUnsavedLive": .verb("keep_settings"),
        "clearClipboard": .verb("clipboard.clear_history"),
        "retryClipboard": .verb("clipboard.retry"),
        "turnOnClipboard": .verb("clipboard.switch_history"),
        "turnOffClipboard": .verb("clipboard.switch_history"),
        "turnOnClipboardWithDefaults": .verb(
            "clipboard.use_default_settings"
        ),
        "takeOverHyperRemap": .verb("take_over_hyper_remap"),
        "revertAll": .verb("revert_settings"),
        "revertLive": .verb("revert_settings"),
        "revertUnsavedLive": .verb("revert_settings"),
        "stepKiwiHubSide": .verb("kiwihub.set_side_order"),
        "reorderKiwiHubSides": .verb("kiwihub.set_side_order"),
        "discardSavedArrangement": .verb("discard_saved_arrangement"),
        "resetAllSettings": .verb("reset_all_settings"),
        "exportBackup": .verb("export_setup"),
        "restoreBackup": .verb("restore_setup"),
        "restoreSetup": .verb("restore_setup"),
        "exportLog": .verb("export_log"),
        "reportProblem": .verb("report_problem"),
        "chooseSyncFolder": .verb("set_sync_folder"),
        "keepFoldersSetup": .verb("sync_from_folder"),
        "keepThisMacsSetup": .verb("sync_from_this_mac"),
        "follow": .exempt(
            .presentation,
            reason: "shows a What's new row's control"
        ),
    ]

    /// Names that start like an act and are none: reads, the
    /// draft's own staging, and what follows another door's write.
    private static let notActions: [String: ActionRoute] = [
        "takeSavedLayers": .notAnAction(
            reason: "takes unsaved layer edits out of the page"
        ),
        "turnOffGestures": .notAnAction(
            reason: "a layer's revert, which drops the draft's own edit"
        ),
        "adoptCapturedSpaces": followsLive,
        "adoptForgottenSetup": followsLive,
        "adoptKeptLayout": followsLive,
        "adoptLiveWrite": followsLive,
        "adoptProfilesChange": followsLive,
        "adoptRuleKeep": followsLive,
        "adoptShortcutAdd": followsLive,
        "adoptShortcutDrop": followsLive,
        "adoptSyncedChange": followsLive,
        "mergeLiveSpaces": followsLive,
        "revert": draftOnly,
        "forgetReach": draftOnly,
        "overwriteProfile": draftOnly,
        "discardDialogDismissed": reads,
        "followStatus": reads,
        "loadGuiConfig": reads,
        "mergeNeighbours": reads,
        "restoreChoices": reads,
        "revertCompanions": reads,
        "revertTakesGroup": reads,
        "takeMacOSChordsForRecording": .notAnAction(
            reason: "holds macOS's chords while a recorder listens"
        ),
    ]

    private static let followsLive = ActionRoute.notAnAction(
        reason: "brings the open draft up to another door's write"
    )
    private static let draftOnly = ActionRoute.notAnAction(
        reason: "drops or saves the draft; each edit answers for itself"
    )
    private static let reads = ActionRoute.notAnAction(
        reason: "reads, or hears a dialog close; changes nothing"
    )

    static let statusMenu: [String: ActionRoute] = [
        "openDashboard": .verb("open_settings"),
        "showWhatsNew": .verb("open_whats_new"),
        "openUpdate": .verb("check_for_updates"),
        "openDesktopOverview": .verb("kiwihub.show"),
        "toggleTilingFromMenu": .verb("toggle_tiling"),
        "terminate": .verb("quit_kiwidesk"),
        "showConfigIssues": .verb("open_config_issues"),
        "showSyncStatus": .verb("open_settings"),
        "startTiling": .exempt(
            .ruledOut,
            reason: "the first start stays the user's own click (#4188)"
        ),
        "showAccessibilityHelp": .exempt(
            .outsideConsent,
            reason: "leads to macOS's Accessibility grant"
        ),
        "pressed": .notAnAction(reason: "the icon's own press"),
    ]
}
