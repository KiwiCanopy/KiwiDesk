import KiwiDeskCore

/// Catalog declarations for Whole App settings destinations
/// (`SettingsDestination.wholeApp`, `SettingsCatalog+ThisProfile.swift`).

struct ProfilesControls: Sendable {
    let savedProfiles = SettingsControl(
        "profiles.saved.title",
        "Your profiles"
    )
    /// The Starter's card under Your profiles (#3644).
    let builtIn = SettingsControl(
        "profiles.built_in.title",
        "Built-in"
    )
    /// Resolution readout card (#678 turn 13a).
    let whichProfileLoads = SettingsControl(
        "profiles.which_loads.title",
        "Which profile loads"
    )
    /// Desktop-specific profile bindings drawer (#678 turn 13a).
    let desktops = SettingsDrawer(
        "desktops.title",
        "Profiles per macOS Desktop"
    )
    /// The Known screen setups card (#3324), declared with its
    /// child so a search hit on Forget opens it (#1250).
    let knownSetups = SettingsDrawer(
        "profiles.known.title",
        "Known screen setups",
        children: KnownSetupsControls()
    )
}

/// Profiles ▸ Known screen setups rows, keyed on the census label.
struct KnownSetupsControls: Sendable {
    let forget = SettingsControl(
        "profiles.known.forget",
        "Forget Setup…"
    )
}

struct AppRulesControls: Sendable {
    let spaceList = SettingsControl(
        "app_rules.space_list.title",
        "Open in a Space"
    )
    let floatList = SettingsControl(
        "app_rules.float_list.title",
        "Float"
    )
    let automaticList = SettingsControl(
        "app_rules.auto_list.title",
        "Automatic floating"
    )
    /// The Automatic floating card's exceptions (#4152 ▸ Ruling 9).
    let tileExceptions = SettingsDrawer(
        "app_rules.tile_exceptions",
        "Tile instead",
        children: TileExceptionControls()
    )
}

struct GeneralControls: Sendable {
    // Grouped by the RULE they share, not by topic: none is
    // part of a profile and none is touched by Save — the heading
    // says so, or Revert appears to undo them and does not (6b
    // audit, fourth finding).
    let appliesImmediatelyCard = SettingsControl(
        "general.applies_immediately.title",
        "Changes apply at once, in every profile"
    )
    /// The Sync across Macs group, where the quick menu's Sync
    /// Paused… row lands (#3088); keyed on its census label.
    let syncAcrossMacs = SettingsControl(
        "general.sync",
        "Sync across Macs"
    )
    /// The support strip's heading at General's foot (#4152).
    let support = SettingsControl(
        "support.heading",
        "Community & Support"
    )
    /// The support strip's links at General's foot, which search
    /// reaches now that Settings opens on the last page; the
    /// report link's words go to the Log row (#4152, #3214).
    let whatsNew = SettingsControl("support.footer.whats_new", "What's new")
    let tour = SettingsControl("support.footer.tour", "Show me around")
    let about = SettingsControl("support.footer.about", "About KiwiDesk")
    /// Declared with its children so a search hit on any of
    /// them opens the drawer it lands in (#1250).
    let generalAdvanced = SettingsDrawer(
        "general.advanced.title",
        "Files & Reset",
        children: GeneralAdvancedControls()
    )
}

/// General ▸ Files & Reset rows, keyed on their census label keys so
/// the census hit resolves to the row (#1250).
struct GeneralAdvancedControls: Sendable {
    let configFile = SettingsControl(
        "general.advanced.config_file",
        "Configuration file"
    )
    let editLua = SettingsControl(
        "general.advanced.edit_lua",
        "Edit init.lua directly"
    )
    let exportBackup = SettingsControl(
        "general.advanced.backup.export",
        "Export KiwiDesk Backup…"
    )
    let exportLog = SettingsControl(
        "general.advanced.log.export",
        "Export Log…"
    )
    let logRange = SettingsControl(
        "general.advanced.log.range",
        "Time range"
    )
    let discardArrangement = SettingsControl(
        "general.advanced.discard_arrangement",
        "Discard Saved Window Arrangement"
    )
    let resetAll = SettingsControl(
        "general.advanced.reset_all",
        "Reset All Settings…"
    )
    let restoreBackup = SettingsControl(
        "general.advanced.backup.restore",
        "Restore from Backup…"
    )
}
