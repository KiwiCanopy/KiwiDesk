@testable import KiwiDesk

/// The census roster's routes (#4188): every surfaced row that is
/// no plain setting, so a setting stored outside the config counts.
enum ActionRoutes {
    static let census: [SettingKey: ActionRoute] = [
        .ai(.addToClaudeDesktop): .exempt(
            .outsideConsent,
            reason: "Claude Desktop asks in its own dialog"
        ),
        .ai(.copySetupPrompt): copiesText,
        .ai(.promptLook): copiesText,
        .ai(.promptMigrate): copiesText,
        .ai(.promptAppRules): copiesText,
        .ai(.promptSpaces): copiesText,

        .appRules(.appRulesAddSpace): .verb("app_rule.set_space"),
        .appRules(.spaceRuleDelete): .verb("app_rule.remove_space"),
        .appRules(.appRulesAddFloat): .verb("app_rule.set_float"),
        .appRules(.floatRuleDelete): .verb("app_rule.remove_float"),
        .appRules(.appRulesAddTile): .gap(
            issue: 4363,
            verb: "app_rule.set_tile"
        ),
        .appRules(.tileRuleDelete): .gap(
            issue: 4363,
            verb: "app_rule.remove_tile"
        ),

        .borders(.borderFitGaps): .verb("border.fit_gaps"),
        .borders(.borderFitGapsExtraSpacing): .verb("border.fit_gaps"),

        .clipboard(.removeAfter): .verb("clipboard.set_remove_after"),
        .clipboard(.historyLimit): .verb("clipboard.set_history_limit"),
        .clipboard(.skipLargerThan): .verb(
            "clipboard.set_skip_larger_than"
        ),
        .clipboard(.recordRemoteCopies): .verb(
            "clipboard.set_record_remote_copies"
        ),
        .clipboard(.clear): .verb("clipboard.clear_history"),

        .general(.language): .gap(issue: 4366, verb: "set_language"),
        .general(.appearance): .gap(
            issue: 4366,
            verb: "set_app_appearance"
        ),
        .general(.startAtLogin): .gap(
            issue: 4366,
            verb: "set_open_at_login"
        ),
        .general(.installUpdatesAutomatically): .gap(
            issue: 4366,
            verb: "set_install_updates_automatically"
        ),
        .general(.syncFolder): .gap(issue: 4370, verb: "set_sync_folder"),
        .general(.syncFollows): .gap(
            issue: 4370,
            verb: "set_sync_following"
        ),
        .general(.advancedEditLua): .exempt(
            .presentation,
            reason: "opens init.lua in its editor"
        ),
        .general(.advancedDiscardArrangement): .verb(
            "discard_saved_arrangement"
        ),
        .general(.advancedResetAll): .verb("reset_all_settings"),
        .general(.advancedExportBackup): .verb("export_setup"),
        .general(.advancedRestoreBackup): .verb("restore_setup"),
        .general(.advancedExportLogRange): .gap(
            issue: 4364,
            verb: "export_log"
        ),
        .general(.advancedExportLog): .gap(
            issue: 4364,
            verb: "export_log"
        ),

        .profiles(.profilesLoad): .verb("load_profile"),
        .profiles(.profilesDelete): .verb("delete_profile"),
        .profiles(.profilesRename): .gap(
            issue: 4360,
            verb: "rename_profile"
        ),
        .profiles(.profilesAddScreenSetup): .gap(
            issue: 4360,
            verb: "claim_monitor_set"
        ),
        .profiles(.profilesForgetSetup): .verb("forget_monitor_set"),
        .profiles(.starterLoad): .verb("load_profile"),
        .profiles(.starterRestore): .gap(
            issue: 4360,
            verb: "restore_starter"
        ),

        .screens(.orphanPinClear): .gap(issue: 4360, verb: "unpin_space"),
        .screens(.defaultProfile): .verb("set_default_profile"),

        .shortcuts(.import): .gap(issue: 4367, verb: "import_shortcuts"),
        .shortcuts(.restoreDefaults): .gap(
            issue: 4363,
            verb: "shortcut.restore_defaults"
        ),

        .spaces(.spacesDelete): .verb("delete_space"),
        .spaces(.spacesAddToProfile): .verb("create_space"),
        .spaces(.spaceOverrideResetActive): .gap(
            issue: 4362,
            verb: "reset_space_overrides"
        ),
        .spaces(.spaceOverrideResetAll): .gap(
            issue: 4362,
            verb: "reset_space_overrides"
        ),
    ].merging(looks) { _, second in second }

    private static let copiesText = ActionRoute.exempt(
        .presentation,
        reason: "copies a text to paste elsewhere"
    )

    /// Looks, palettes and the two group colours.
    private static let looks: [SettingKey: ActionRoute] = [
        .colours(.accentPaint): .verb("kiwishelf.set_active_item_color"),
        .colours(.secondAccentPaint): .verb(
            "space_bar.set_focused_item_color"
        ),
        .colours(.paletteApply): .gap(issue: 4361, verb: "palette.apply"),
        .colours(.paletteSave): .gap(issue: 4361, verb: "palette.save"),
        .colours(.paletteRename): .gap(issue: 4361, verb: "palette.rename"),
        .colours(.paletteExport): .gap(issue: 4361, verb: "palette.export"),
        .colours(.paletteDelete): .gap(issue: 4361, verb: "palette.delete"),
        .colours(.paletteImport): .gap(issue: 4361, verb: "palette.import"),
        .colours(.lookApply): .verb("look.apply"),
        .colours(.lookSave): .verb("look.save"),
        .colours(.lookDelete): .verb("look.delete"),
        .colours(.lookRename): .gap(issue: 4361, verb: "look.rename"),
        .colours(.lookExport): .gap(issue: 4361, verb: "look.export"),
        .colours(.lookImport): .gap(issue: 4361, verb: "look.import"),
        .colours(.lookKeepPreviousColors): .gap(
            issue: 4368,
            verb: "look.apply",
            argument: "keep_colors"
        ),
        .colours(.lookAppliesTo): .gap(issue: 4368, verb: "look.set_shared"),
        .colours(.lookChooseWallpaper): setsWallpaper,
        .colours(.lookUseCurrentWallpaper): setsWallpaper,
        .colours(.lookUseOwnWallpaper): setsWallpaper,
        .colours(.lookRemoveWallpaper): setsWallpaper,
        .colours(.lookBrowse): .exempt(
            .presentation,
            reason: "opens a web page"
        ),
        .colours(.lookShare): .exempt(
            .presentation,
            reason: "opens the share form's web page"
        ),
    ]

    static let setsWallpaper = ActionRoute.gap(
        issue: 4368,
        verb: "look.set_wallpaper"
    )
}
