/// Settings census gate vocabulary (#678).

/// Runtime condition gating row availability or presence (#342, #390, #578,
/// #1071).
enum SettingRuntimeGate: Hashable {
    /// A stored profile is being edited, so global settings are locked.
    case editingStoredProfile
    /// Presets apply only where the screen count matches; lineup
    /// cells only where the target holds the connected setup (#3821).
    case screenCountMismatch
    /// Login item follows SMAppService status (#342).
    case loginItemServiceStatus
    /// LaunchAgent service is already loaded (#1071).
    case autoStartServiceLoaded
    /// The running copy is App-Translocated, so a path an outside
    /// launcher would keep dies at relaunch (#1685).
    case runningCopyTranslocated
    /// Sparkle refuses automatic install: no update channel, or
    /// automatic checks are off (#1542).
    case automaticInstallUnavailable
    /// `init.lua` owns the config, so a General row that stores in
    /// `gui.json` has no store to write (#1741).
    case luaOwnsConfig
    /// Every bar reads Always on every layout and screen, so no
    /// bar ever reveals (owner ruling, 2026-10-21).
    case noBarHides
    /// Nothing rests as a handle on any layout or screen — no Auto
    /// bar, no Pocket handle, no maximized reveal — so the handle
    /// thickness sizes nothing (#3451).
    case noHandleRests
    /// No bar rests on screen in any layout or on any screen, so
    /// the tiling-off bars tick hides nothing (#3089).
    case noBarShows
    /// The Space Bar, every App Bar and the Pocket are Hidden, so
    /// the maximized edge reveal brings nothing in (#3346 ▸ 9).
    case nothingRevealsMaximized
    /// The focus border is off, so the tiling-off border tick
    /// hides nothing (#3089).
    case focusBorderOff
    /// Space reset is inert when no overrides exist.
    case spaceHasNoOverrides
    /// macOS Reduce Motion greys animations card.
    case reduceMotion
    /// macOS Reduce transparency greys the Liquid Glass card
    /// (#1418) — the stored value is untouched (#1374).
    case reduceTransparency
    /// Space pinned to a disconnected screen.
    case orphanPinsExist
    /// Fewer than two areas are connected, so a lineup has nothing
    /// to group (#3821).
    case oneAreaConnected
    /// Stored profile edited while screens are disconnected.
    case screensDisconnected
    /// Palettes that carry neon Glow pairing (#578).
    case paletteGlowPairing
    /// A look click replaced colours no saved palette brings back,
    /// so the row offers them (#1752).
    case lookReplacedUnsavedColors
    /// Unadopted shortcuts present in init.lua.
    case luaImportAvailable
    /// Restore Defaults greys while the default layer matches the
    /// shipped set (#3074); off `default` its container is not drawn
    /// (#3260).
    case defaultsToRestore
    /// No two-finger swipe runs the pan, so Long swipes reach no
    /// binding (#3369).
    case noPanSwipe
    /// Non-default layer exists in configuration.
    case layersExist
    /// A Track space exists or a Track verb is bound (#1440) —
    /// the rows are an OFFER until the layout is in play.
    case trackInUse
    /// Liquid Glass unavailable on pre-macOS 26 (#390).
    case liquidGlassUnavailable
    /// A stored profile of a config the GUI does not manage is
    /// being edited: that Save has no sidecar to file a Desktop
    /// binding in, or one nothing reads (#1392).
    case noBindingStore
    /// KiwiHub's Desktops side is off, so nothing draws its rows
    /// (#4460).
    case desktopsSideOff
    /// The clipboard history is off, and off stores no setting
    /// (#4167).
    case clipboardOff
    /// The clipboard settings do not read, so none can be changed
    /// (#4167).
    case clipboardSettingsUnreadable
    /// The window-management bridge is absent on this macOS
    /// (#1145) — the row HIDES, per `canDriveDesktops`' ruling:
    /// no setting or mode reaches the capability, so a grey
    /// would invite an action with no path.
    case desktopBridgeAbsent
}

/// Gating specification for disabled or conditionally surfaced setting rows
/// (#406).
enum SettingGate: Hashable {
    /// The owner names WHERE the cause lives, for
    /// `GateReasonPlacement`; the condition itself is the area
    /// resolver's, and need not be the owner being off — App
    /// Rules is gated on the Space list being EMPTY (#1022).
    case setting(SettingKey)
    case anyOf([SettingKey])
    case runtime(SettingRuntimeGate)
    /// Row is inert while any of these conditions holds.
    case runtimeAnyOf([SettingRuntimeGate])

    /// The setting rows this gate reads.
    var settings: [SettingKey] {
        switch self {
        case .setting(let key): return [key]
        case .anyOf(let keys): return keys
        case .runtime, .runtimeAnyOf: return []
        }
    }

    /// The runtime conditions this gate names.
    var runtimeConditions: [SettingRuntimeGate] {
        switch self {
        case .setting, .anyOf: return []
        case .runtime(let condition): return [condition]
        case .runtimeAnyOf(let conditions): return conditions
        }
    }
}
