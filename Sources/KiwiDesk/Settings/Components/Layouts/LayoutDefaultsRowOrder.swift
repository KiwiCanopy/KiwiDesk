import KiwiDeskCore

/// Display order for Layout Defaults settings rows
/// (`LayoutDefaultsCensusRenderTests`,
/// `noRowIsBehindADisclosure`, #678 Phase 3).
enum LayoutDefaultsRowOrder {
    /// The minimum window size master, then its per-layout
    /// followers, which its drawer draws (#2237).
    static let general: [SettingKey] =
        [.behaviour(.minWindowSize)]
        + MinSizeText.followers.map(SettingKey.behaviour)

    /// The Maximize card's shape table (#3062): the two shares in
    /// the Shortcuts rows' order, then where both grow from, one
    /// column each.
    static let maximizeColumns: [SettingKey] = [
        .behaviour(.maximizeHeightShare),
        .behaviour(.maximizeWidthShare),
        .behaviour(.maximizeAnchor),
    ]

    /// The whole Maximize card: its table's columns, then whether a
    /// new Maximize follows focus (#3280) and whether the bars come
    /// in at the screen edge over a maximized window (#3346).
    /// `MaximizeCard` walks the entries after the columns below its
    /// table.
    static let maximize: [SettingKey] =
        maximizeColumns + [
            .behaviour(.maximizeFollowFocus),
            .kiwishelf(.maximizedVisibility),
        ]

    static let bsp: [SettingKey] = [
        .layout(.bspStrategy),
        .layout(.bspSplitRatioH),
        .layout(.bspSplitRatioV),
        .layout(.bspNewWindowPlacement),
    ]

    static let stack: [SettingKey] = [
        .layout(.stackMasterCount),
        .layout(.stackMasterOrientation),
        .layout(.stackMasterRatio),
        .layout(.stackFillWhenAlone),
        .layout(.stackStackPosition),
        .layout(.stackNewWindowPlacement),
    ]

    /// Scrolling layout settings including focus animations.
    static let scrolling: [SettingKey] = [
        .layout(.scrollingOrientation),
        .layout(.scrollingAnchor),
        .layout(.scrollingSlotSizeUnit),
        .layout(.scrollingSlotSizeValue),
        .layout(.scrollingSlotSizeCount),
        .layout(.scrollingFillWhenAlone),
        .layout(.scrollingSharedTracks),
        .layout(.scrollingNewWindow),
        .layout(.scrollingNewWindowPlacement),
        .colours(.animationsOnScrolling),
    ]

    static let grid: [SettingKey] = [
        .layout(.gridType),
        .layout(.gridFillEmptyCells),
        .layout(.gridSplitDirection),
        .layout(.gridAutoSize),
        .layout(.gridColumns),
        .layout(.gridRows),
        .layout(.gridNewWindowPlacement),
    ]

    static let monocle: [SettingKey] = [
        .layout(.monocleOrientation),
        .layout(.monocleHideStyle),
        .layout(.monocleMaximizeWindows),
        .layout(.monocleNewWindowPlacement),
    ]

    static let track: [SettingKey] = [
        .layout(.trackAxis),
        .layout(.trackNewWindow),
        .layout(.trackNewWindowPosition),
        .layout(.trackAutoTracks),
        .layout(.trackLimit),
    ]

    /// Setting rows for specified layout mode (`placementTabs`).
    static func rows(for mode: LayoutMode) -> [SettingKey] {
        switch mode {
        case .bsp: return bsp
        case .stack: return stack
        case .scrolling: return scrolling
        case .grid: return grid
        case .monocle: return monocle
        case .track: return track
        case .floating: return []
        }
    }

    /// Settings container associated with layout mode.
    static func container(
        for mode: LayoutMode
    ) -> SettingsContainer? {
        switch mode {
        case .bsp: return .bsp
        case .stack: return .stack
        case .scrolling: return .scrolling
        case .grid: return .grid
        case .monocle: return .monocle
        case .track: return .track
        case .floating: return nil
        }
    }
}
