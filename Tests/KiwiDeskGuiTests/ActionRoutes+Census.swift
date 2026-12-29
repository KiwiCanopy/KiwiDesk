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
        .appRules(.appRulesAddTile): .gap("app_rule.set_tile"),
        .appRules(.tileRuleDelete): .gap("app_rule.remove_tile"),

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

        .desktopOverview(.spaceIcons): .verb("kiwihub.set_space_parts"),
        .desktopOverview(.layoutSymbols): .verb(
            "kiwihub.set_space_parts"
        ),

        .general(.language): .gap("set_language"),
        .general(.appearance): .gap("set_app_appearance"),
        .general(.startAtLogin): .gap("set_open_at_login"),
        .general(.installUpdatesAutomatically): .gap(
            "set_install_updates_automatically"
        ),
        .general(.syncFolder): .gap("set_sync_folder"),
        .general(.syncFollows): .gap("set_sync_following"),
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
        .general(.advancedExportLogRange): .gap("export_log"),
        .general(.advancedExportLog): .gap("export_log"),

        .profiles(.profilesLoad): .verb("load_profile"),
        .profiles(.profilesDelete): .verb("delete_profile"),
        .profiles(.profilesRename): .gap("rename_profile"),
        .profiles(.profilesAddScreenSetup): .gap("claim_monitor_set"),
        .profiles(.profilesForgetSetup): .verb("forget_monitor_set"),
        .profiles(.starterLoad): .verb("load_profile"),
        .profiles(.starterRestore): .gap("restore_starter"),

        .screens(.orphanPinClear): .gap("unpin_space"),
        .screens(.defaultProfile): .verb("set_default_profile"),

        .shortcuts(.import): .gap("import_shortcuts"),
        .shortcuts(.restoreDefaults): .gap("shortcut.restore_defaults"),

        .spaces(.spacesDelete): .verb("delete_space"),
        .spaces(.spacesAddToProfile): .verb("create_space"),
        .spaces(.spaceOverrideResetActive): .gap("reset_space_overrides"),
        .spaces(.spaceOverrideResetAll): .gap("reset_space_overrides"),
    ].merging(looks) { _, second in second }

    private static let copiesText = ActionRoute.exempt(
        .presentation,
        reason: "copies a text to paste elsewhere"
    )

    /// Looks, palettes and the two group colours.
    private static let looks: [SettingKey: ActionRoute] = [
        // Each colour the group paints has its own setter; the
        // one it is anchored on stands for them.
        .colours(.accentPaint): .verb("kiwishelf.set_active_item_color"),
        .colours(.secondAccentPaint): .verb(
            "space_bar.set_focused_item_color"
        ),
        .colours(.paletteNeonGlowHint): .exempt(
            .presentation,
            reason: "leads to the glow's own row"
        ),
        .colours(.paletteApply): .gap("palette.apply"),
        .colours(.paletteSave): .gap("palette.save"),
        .colours(.paletteRename): .gap("palette.rename"),
        .colours(.paletteExport): .gap("palette.export"),
        .colours(.paletteDelete): .gap("palette.delete"),
        .colours(.paletteImport): .gap("palette.import"),
        .colours(.lookApply): .verb("look.apply"),
        .colours(.lookSave): .verb("look.save"),
        .colours(.lookDelete): .verb("look.delete"),
        .colours(.lookRename): .gap("look.rename"),
        .colours(.lookExport): .gap("look.export"),
        .colours(.lookImport): .gap("look.import"),
        .colours(.lookKeepPreviousColors): .gap(
            "look.apply",
            argument: "keep_colors"
        ),
        .colours(.lookAppliesTo): .gap("look.set_shared"),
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

    static let setsWallpaper = ActionRoute.gap("look.set_wallpaper")
}
