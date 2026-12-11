/// Display order definitions for Shortcuts settings section (#678,
/// `ShortcutsCensusRenderTests`).
enum ShortcutsRowOrder {
    /// Containers holding a non-empty order list that a bespoke
    /// view draws rather than a standard list loop — Open
    /// applications for its app list, though its KiwiDesk rows
    /// are walked (#1520), and Layout for its cycle list and
    /// switch above the walked shortcuts (#453).
    static let bespokeContainers: Set<SettingsContainer> = [
        .openApplications,
        .layout,
        .pocket,
        .layers,
        .luaBindings,
        .defaultShortcuts,
        .gestures,
        .modifierKeys,
        .macosDesktops,
    ]

    /// The Mouse & Trackpad part's settings; an edit to the part's
    /// order reorders this list to match. The explainer entries
    /// are not settings.
    static let gesturesMore: [SettingKey] = [
        .shortcuts(.scrollNaturalMouse),
        .shortcuts(.gestureBindings),
        .shortcuts(.scrollNaturalTrackpad),
        .shortcuts(.scrollLongSwipes),
        .shortcuts(.scrollStepLength),
        .behaviour(.mouseHoverFocus),
        .behaviour(.mouseHoverFocusDelay),
        .behaviour(.mouseFollowsFocus),
    ]

    /// Show & hide ▸ KiwiHub order: its sides in the order of their keys,
    /// J K L (#2246, #2265), the window switcher's last-app opener
    /// beside its own (#3135), then the Desktop overview (#1229).
    static let kiwiHubAtRest: [SettingKey] = [
        .shortcuts(.jumpToWindow),
        .shortcuts(.jumpToLastApp),
        .shortcuts(.showShortcuts),
        .shortcuts(.viewPicker),
        .shortcuts(.desktopOverview),
    ]

    /// Focus group order: the wrap setting above the direction keys
    /// it governs (#2493), directions, the Space steps, the lineups
    /// (#3821), the history setting above its two rows (#1655), live spaces.
    static let focusAtRest: [SettingKey] = [
        .shortcuts(.focusWrap),
        .shortcuts(.focusDir),
        .shortcuts(.screenLast),
        .shortcuts(.spaceStep),
        .shortcuts(.lineupStep),
        .shortcuts(.showLineup),
        .shortcuts(.spaceHistory),
        .shortcuts(.spaceHistoryStep),
        .shortcuts(.spaceLast),
        .shortcuts(.goToSpace),
    ]

    /// Show & hide ▸ KiwiVision order: its toggle (#2312), then a row
    /// per lens (#2103 ruling 42).
    static let kiwiVisionAtRest: [SettingKey] = [
        .shortcuts(.toggleKiwiVision),
        .shortcuts(.toggleLens),
    ]

    /// Show & hide ▸ KiwiShelf order: Space Bar first, as in the
    /// Show group (#761).
    static let kiwishelfAtRest: [SettingKey] = [
        .shortcuts(.toggleSpaceBar),
        .shortcuts(.toggleAppBar),
    ]

    /// Move windows group order: swaps, the last-screen moves
    /// (#3117), then space moves.
    static let moveWindowsAtRest: [SettingKey] = [
        .shortcuts(.swapDir),
        .shortcuts(.screenMove),
        .shortcuts(.moveToSpace),
        .shortcuts(.moveToSpaceFollow),
    ]

    /// The macOS Desktops section (#2655), after Move windows:
    /// KiwiDesk's own Spaces lead, and a Desktop row is the way
    /// out into macOS. The switch cue first, drawn by
    /// `DesktopCueRow` (#2142); Go to Desktop at rest; the moves,
    /// one interleaved run, behind the section's drawer.
    static let macosDesktopsList: [SettingKey] = [
        .shortcuts(.desktopCue)
    ]

    static let macosDesktopsAtRest: [SettingKey] = [
        .shortcuts(.focusDesktop)
    ]

    static let macosDesktopsMore: [SettingKey] = [
        .shortcuts(.moveToDesktop),
        .shortcuts(.moveToDesktopFollow),
    ]

    /// The Track families, behind their own offer in Move windows
    /// (#1440).
    static let moveWindowsTrackFamilies: [SettingKey] = [
        .shortcuts(.moveWindowToTrack),
        .shortcuts(.swapWithTrack),
    ]

    /// Families whose instances interleave per target rather than stacking.
    static let interleavedRuns: [[SettingKey]] = [
        [.shortcuts(.moveToSpace), .shortcuts(.moveToSpaceFollow)],
        [
            .shortcuts(.moveToDesktop),
            .shortcuts(.moveToDesktopFollow),
        ],
    ]

    /// Interleaved run starting at `key`, if any.
    static func interleavedRun(
        startingAt key: SettingKey
    ) -> [SettingKey]? {
        interleavedRuns.first { $0.first == key }
    }

    /// True if `key` is a non-leading member of an interleaved run.
    static func isInterleavedFollower(_ key: SettingKey) -> Bool {
        interleavedRuns.contains {
            $0.dropFirst().contains(key)
        }
    }

    /// The Layout group's setting rows, above its shortcuts:
    /// the cycle list and the plate's switch (#453, #2144),
    /// drawn by `LayoutCycleRow` and `LayoutCueRow`.
    static let layoutList: [SettingKey] = [
        .shortcuts(.modeCycle),
        .shortcuts(.modeCue),
    ]

    /// The Modifier keys card's rows, drawn by `ModifierKeysCard`:
    /// the Hyper key's recorder (#1870), the move offer under it
    /// (#2460), then the sides switch (#2601).
    static let modifierKeysList: [SettingKey] = [
        .shortcuts(.hyperKey),
        .shortcuts(.shortcutBase),
        .shortcuts(.modifierSides),
    ]

    /// Layout group order (#453): `KeybindingCatalog
    /// .layoutCycleRows` orders the rows inside the cycle family.
    static let layoutAtRest: [SettingKey] = [
        .shortcuts(.layoutCycle)
    ]

    /// Size & float order: resize pairs and the reset that undoes
    /// them (#2303), the Maximize rows, the float and sticky
    /// toggles, then the Tiling off block closing the card, its
    /// key first (#3160).
    static let sizeAndFloatAtRest: [SettingKey] = [
        .shortcuts(.growWidth),
        .shortcuts(.shrinkWidth),
        .shortcuts(.growHeight),
        .shortcuts(.shrinkHeight),
        .shortcuts(.resetSizes),
        .shortcuts(.undoLayout),
        .shortcuts(.redoLayout),
        .shortcuts(.maximize),
        .shortcuts(.maximizeHeight),
        .shortcuts(.maximizeWidth),
        .shortcuts(.toggleFloating),
        .shortcuts(.toggleSticky),
        // One view draws the key and its three options under the
        // block's sub-header (#3089, #3160).
        .shortcuts(.toggleTiling),
        .behaviour(.tilingStart),
        .behaviour(.tilingOffHidesBorders),
        .behaviour(.tilingOffHidesBars),
    ]

    /// The Pocket card (#2680): what it holds (`pocketList`, drawn
    /// first by `PocketGroup`, #2678), then its keys; where it
    /// sits is KiwiShelf's card.
    static let pocketAtRest: [SettingKey] = [
        .shortcuts(.pocket),
        .shortcuts(.pocketWindow),
        .shortcuts(.pocketList),
    ]

    /// The Pocket card's per-app keys, drawn by their own view
    /// after its two keys (#2612).
    static let pocketApps: [SettingKey] = [
        .shortcuts(.pocketApps)
    ]

    /// Size & float's `.showMore` tier, empty since #1255 took
    /// its one row to Behaviour. Kept rather than deleted: a
    /// census key authored at this tier reds
    /// `ShortcutsCensusRenderTests` against this list, which is
    /// what says the drawer has to be built again before that
    /// key can draw.
    static let sizeAndFloatMore: [SettingKey] = []

    /// Open applications group order: the per-app list, drawn by
    /// its own view.
    static let openApplicationsAtRest: [SettingKey] = [
        .shortcuts(.openApplications)
    ]

    /// Show & hide ▸ KiwiDesk, below KiwiVision (#1520, #3184).
    static let showHideKiwiDesk: [SettingKey] = [
        .shortcuts(.openSettings),
        .shortcuts(.lookPicker),
    ]

    /// Layers group order behind disclosure.
    static let layersMore: [SettingKey] = [
        .shortcuts(.layers),
        .shortcuts(.layersReach),
        .shortcuts(.layersIcon),
        .shortcuts(.switchToLayer),
    ]

    /// Advanced Lua bindings behind disclosure.
    static let luaBindingsMore: [SettingKey] = [
        .shortcuts(.advanced)
    ]

    /// The Default shortcuts row's import action (#3074).
    static let luaBindingsAtRest: [SettingKey] = [
        .shortcuts(.import)
    ]

    /// The Default shortcuts row's restore action (#3074).
    static let defaultShortcutsAtRest: [SettingKey] = [
        .shortcuts(.restoreDefaults)
    ]
}
