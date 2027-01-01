/// Titled card or group within an area. Spans multiple areas where relevant.
enum SettingsContainer: CaseIterable, Hashable {
    case advanced
    /// KiwiVision ▸ Dim and blur (#2103).
    case kiwiVisionLevels
    /// KiwiVision ▸ System appearance (#2103).
    case kiwiVisionAppearance
    /// KiwiVision ▸ Stays clear (#2103 ruling 18).
    case kiwiVisionClear
    /// KiwiVision ▸ Maximize (#3064).
    case kiwiVisionMaximize
    /// KiwiVision ▸ Never dimmed (#2103 rulings 26–27).
    case kiwiVisionNeverDimmed
    /// KiwiVision ▸ the lens strip and the lens page drawn per live
    /// lens (#2103 rulings 29, 46–54).
    case kiwiVisionLenses
    /// AI ▸ Set up (#1685).
    case aiSetup
    /// AI ▸ Ready-made prompts (#1685).
    case readyMadePrompts
    /// Colors & glass' first role group (#1857): the hue the
    /// active Space, the focus border and the drag drop zone share.
    case accent
    case appBar
    case borders
    case bsp
    case defaultShortcuts
    case dragAndDrop
    /// Bars & Pocket's Each bar and Pocket card (#4152 ▸ lane 6).
    case eachBar
    case essentialSettings
    case focus
    case floatRules
    /// App Rules ▸ Automatic floating (#2173).
    case automaticFloating
    case focusBorder
    case gaps
    case general
    /// Layout Defaults' Maximize card (#3062), beside the
    /// minimum window size.
    case maximize
    case glass
    case grid
    case habits
    /// Shortcuts' Show & hide card: KiwiHub's sides
    /// (#2265), the bars' show/hide (#761), and KiwiVision's
    /// toggle and lenses (#2312), one sub-group each.
    case showHide
    case kiwishelf
    case appliesImmediately
    case layers
    case looks
    /// Shortcuts' Layout group (#453).
    case layout
    /// Spaces' Lineups card (#3821).
    case lineups
    case luaBindings
    case screenFingerprints
    /// Screens' New screens card: this Mac's default per count
    /// (#3648).
    case newScreens
    /// Colors & glass' second role group (#1857).
    case secondAccent
    case monocle
    case motion
    /// Mouse & Trackpad's four cards that hold a setting (#4152 ▸
    /// lane 5a).
    case mouseGestures
    case trackpadGestures
    case hoverFocus
    /// KiwiHub's Sides card (#4166).
    case kiwiHubSides
    /// KiwiHub's Spaces side card (#4460).
    case desktopOverview
    /// The Space overview's card on the KiwiHub page (#4528).
    case spaceOverview
    /// KiwiHub's Clipboard history card (#4167).
    case clipboardHistory
    case pointerFollowsFocus
    /// The Modifier keys card, above the layer header: the Hyper
    /// key (#1870), the base (#2460) and the sides switch (#2601).
    case modifierKeys
    case moveWindows
    /// Shortcuts' macOS Desktops section (#2655): Go to Desktop at
    /// rest, the moves behind its drawer.
    case macosDesktops
    case openApplications
    case optionalSettings
    case palettes
    case perSpaceOverrides
    /// The Pocket cards: its keys on Shortcuts (#2680), its
    /// settings on Bars & Pocket (#4152 ▸ lane 6).
    case pocket
    case pinnedToDisconnectedScreens
    case profilesPerMacOSSpace
    /// Profiles' Known screen setups card (#3324).
    case knownScreenSetups
    /// Profiles' Built-in card: the one Starter row (#3644).
    case builtInProfiles
    case savedProfiles
    case scrolling
    case sizeAndFloat
    case spaceBar
    /// Looks & Animations' app-wide Space switch card (#3218).
    case spaceSwitch
    case spaceList
    case spacePlacement
    case spaceRules
    case stack
    case stickyWindows
    case track
    /// Colors & glass' window-mark colours (#1857).
    case windowMarks

    /// Container-level gate that greys member rows as a unit.
    var gate: SettingGate? {
        switch self {
        case .glass:
            // The row's own gate HIDES (pre-26); the card greys
            // as a unit under Reduce transparency (#1418), the
            // Motion card's shape.
            return .runtime(.reduceTransparency)
        case .focusBorder:
            return .setting(.borders(.borderEnabled))
        case .motion:
            return .runtime(.reduceMotion)
        case .kiwiVisionLevels:
            // Glass's shape (#1418): the blur greys under Reduce
            // transparency, the dim is exempt.
            return .runtime(.reduceTransparency)
        case .appBar, .spaceBar:
            // A hidden bar's shortcut still shows it, so its style
            // always matters (#761).
            return nil
        case .accent, .advanced, .aiSetup, .readyMadePrompts,
            .kiwiVisionAppearance, .kiwiVisionClear, .kiwiVisionMaximize,
            .kiwiVisionNeverDimmed, .kiwiVisionLenses,
            .borders, .bsp,
            .defaultShortcuts, .dragAndDrop, .eachBar, .essentialSettings,
            .focus, .gaps, .general, .maximize, .grid, .showHide,
            .habits, .kiwishelf, .appliesImmediately, .layers,
            .layout,
            .lineups, .looks, .luaBindings,
            .screenFingerprints, .newScreens, .monocle, .mouseGestures,
            .trackpadGestures, .hoverFocus, .kiwiHubSides,
            .clipboardHistory, .desktopOverview, .spaceOverview,
            .pointerFollowsFocus,
            .modifierKeys,
            .moveWindows, .macosDesktops, .openApplications,
            .optionalSettings, .palettes, .perSpaceOverrides, .pocket,
            .pinnedToDisconnectedScreens,
            .profilesPerMacOSSpace, .knownScreenSetups, .builtInProfiles,
            .floatRules, .secondAccent,
            .spaceRules, .automaticFloating,
            .savedProfiles, .scrolling, .sizeAndFloat,
            .spaceList, .spacePlacement, .spaceSwitch, .stack,
            .stickyWindows, .track, .windowMarks:
            return nil
        }
    }
}

extension SettingsContainer {
    /// The Colors & glass groups that hold colour rows (#2389):
    /// Liquid Glass and the sheen sit beside them in `.glass`.
    static let colourGroups: Set<SettingsContainer> = [
        .accent, .secondAccent, .kiwishelf, .windowMarks,
    ]
}

extension SettingKey {
    /// A colour row of Colors & glass — the one area a colour
    /// renders in (`SettingsColorSurfaceTests`). Membership is by
    /// container, so a colour placed in another container of the
    /// area escapes the readers of this; the palette-count
    /// equality in `SettingsColorSurfaceTests` is what catches it.
    var isColourRow: Bool {
        placement.area == .coloursAndMotion
            && placement.container.map(
                SettingsContainer.colourGroups.contains
            ) == true
    }
}
