import CoreGraphics
import Foundation

/// Codable conformance for TilingSettings (`SettingsCodingTests`).
/// Declared HERE with its implementation: declared on the
/// struct, a gutted extension would let the compiler silently
/// synthesize camelCase/flat coding — this way it is a compile
/// error instead.
extension TilingSettings: Codable {
    enum CodingKeys: String, CodingKey {
        case animations
        case appBar = "app_bar"
        case kiwishelf
        case spaceBar = "space_bar"
        case border
        case sticky
        case floating
        case pocket
        case maximize
        case tiling
        case drag
        case gap
        case layout
        case minWindowSizes = "min_window_size"
        case minWindowSizeOverride = "min_window_size_override"
        case swapSkipsCascade = "swap_skips_cascade"
        case floatPlacement = "float_placement"
        case floatSize = "float_size"
        case floatScaleOnDisplayChange =
            "float_scale_on_display_change"
        case placementOverride =
            "new_window_placement_override"
        case mouse
        case mouseResize = "mouse_resize"
        case shortcutPanel = "shortcut_panel"
        case resize
        case space
        case lookOrigin = "look_origin"
        case lookWallpaper = "look_wallpaper"
        case displayAreas = "display_areas"
    }

    enum SpaceKeys: String, CodingKey {
        case icon
    }

    enum ResizeKeys: String, CodingKey {
        case step
    }

    /// The shortcuts panel's own group (#1307) — a surface, so
    /// it nests like `app_bar` rather than sitting flat.
    enum ShortcutPanelKeys: String, CodingKey {
        case liquidGlass = "liquid_glass"
    }

    enum DragKeys: String, CodingKey {
        case dropZone = "drop_zone"
        case ghost
        case liquidGlass = "liquid_glass"
    }

    /// CaseIterable for `LookKeysCensusTests` (#1739).
    enum GapKeys: String, CodingKey, CaseIterable {
        case global
        case `override`
    }

    enum LayoutKeys: String, CodingKey {
        case bsp
        case grid
        case monocle
        case scroll
        case stack
        case track
    }

    private typealias Container =
        KeyedDecodingContainer<CodingKeys>

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )
        minWindowSizes =
            try container.decodeIfPresent(
                MinWindowSizes.self,
                forKey: .minWindowSizes
            ) ?? MinWindowSizes()
        minWindowSizeOverride =
            try container.decodeIfPresent(
                [SpaceID: MinSize].self,
                forKey: .minWindowSizeOverride
            ) ?? [:]
        swapSkipsCascade =
            try container.decodeIfPresent(
                Bool.self,
                forKey: .swapSkipsCascade
            ) ?? true
        floatPlacement =
            try container.decodeIfPresent(
                FloatPlacement.self,
                forKey: .floatPlacement
            ) ?? .center
        floatSize = try container.decodeIfPresent(
            FloatSize.self,
            forKey: .floatSize
        )
        floatScaleOnDisplayChange =
            try container.decodeIfPresent(
                Bool.self,
                forKey: .floatScaleOnDisplayChange
            ) ?? true
        placementOverride =
            try container.decodeIfPresent(
                [SpaceID: SpawnPlacement].self,
                forKey: .placementOverride
            ) ?? [:]
        kiwishelf =
            try container.decodeIfPresent(
                KiwiShelf.self,
                forKey: .kiwishelf
            ) ?? KiwiShelf()
        appBarStyle =
            try container.decodeIfPresent(
                AppBarStyle.self,
                forKey: .appBar
            ) ?? AppBarStyle()
        spaceBarStyle =
            try container.decodeIfPresent(
                SpaceBarStyle.self,
                forKey: .spaceBar
            ) ?? SpaceBarStyle()
        borderStyle =
            try container.decodeIfPresent(
                BorderStyle.self,
                forKey: .border
            ) ?? BorderStyle()
        stickyStyle =
            try container.decodeIfPresent(
                StickyStyle.self,
                forKey: .sticky
            ) ?? StickyStyle()
        floatingStyle =
            try container.decodeIfPresent(
                FloatingStyle.self,
                forKey: .floating
            ) ?? FloatingStyle()
        pocketStyle =
            try container.decodeIfPresent(
                PocketStyle.self,
                forKey: .pocket
            ) ?? PocketStyle()
        maximize =
            try container.decodeIfPresent(
                MaximizeSettings.self,
                forKey: .maximize
            ) ?? MaximizeSettings()
        tiling =
            try container.decodeIfPresent(
                TilingToggleSettings.self,
                forKey: .tiling
            ) ?? TilingToggleSettings()
        animations =
            try container.decodeIfPresent(
                AnimationSettings.self,
                forKey: .animations
            ) ?? AnimationSettings()
        mouseResize =
            try container.decodeIfPresent(
                MouseResizeMode.self,
                forKey: .mouseResize
            ) ?? .layout
        mouse =
            try container.decodeIfPresent(
                MouseSettings.self,
                forKey: .mouse
            ) ?? MouseSettings()
        lookOrigin = try container.decodeIfPresent(
            ShelfLook.self,
            forKey: .lookOrigin
        )
        lookWallpaper = try container.decodeIfPresent(
            LookWallpaper.self,
            forKey: .lookWallpaper
        )
        displayAreas =
            try container.decodeIfPresent(
                [String: ScreenShares].self,
                forKey: .displayAreas
            ) ?? [:]
        // A split belongs to a screen number, never a fingerprint
        // (#3647 ▸ lane 3).
        if let key = displayAreas.keys.first(where: {
            ScreenSlotKey(parsing: $0)?.areaID != 0
        }) {
            throw DecodingError.dataCorruptedError(
                forKey: .displayAreas,
                in: container,
                debugDescription: "not a screen number: \(key)"
            )
        }
        try decodeGap(from: container)
        try decodeLayout(from: container)
        try decodeDrag(from: container)
        try decodeSpace(from: container)
        try decodeResize(from: container)
        try decodeShortcutPanel(from: container)
    }

    private mutating func decodeResize(
        from container: Container
    ) throws {
        guard container.contains(.resize) else { return }
        let resize = try container.nestedContainer(
            keyedBy: ResizeKeys.self,
            forKey: .resize
        )
        // Clamp at the decode boundary: a hand-edited
        // `resize.step: 1e300` would trap the `Int(...)` read
        // sites that assume a sane value (#386).
        let rawStep =
            try resize.decodeIfPresent(
                CGFloat.self,
                forKey: .step
            ) ?? 50
        resizeStep =
            rawStep.isFinite ? min(max(rawStep, 1), 10_000) : 50
    }

    private mutating func decodeShortcutPanel(
        from container: Container
    ) throws {
        guard container.contains(.shortcutPanel) else { return }
        let panel = try container.nestedContainer(
            keyedBy: ShortcutPanelKeys.self,
            forKey: .shortcutPanel
        )
        shortcutPanelLiquidGlass =
            try panel.decodeIfPresent(
                Bool.self,
                forKey: .liquidGlass
            ) ?? TilingSettings().shortcutPanelLiquidGlass
    }

    private mutating func decodeSpace(
        from container: Container
    ) throws {
        guard container.contains(.space) else { return }
        let space = try container.nestedContainer(
            keyedBy: SpaceKeys.self,
            forKey: .space
        )
        spaceIcons =
            try space.decodeIfPresent(
                [SpaceID: String].self,
                forKey: .icon
            ) ?? [:]
    }

    private mutating func decodeGap(
        from container: Container
    ) throws {
        guard container.contains(.gap) else { return }
        let gap = try container.nestedContainer(
            keyedBy: GapKeys.self,
            forKey: .gap
        )
        gapsGlobal =
            try gap.decodeIfPresent(
                GapSetting.self,
                forKey: .global
            ) ?? GapSetting()
        gapsOverride =
            try gap.decodeIfPresent(
                [SpaceID: GapSetting].self,
                forKey: .override
            ) ?? [:]
    }

    private mutating func decodeLayout(
        from container: Container
    ) throws {
        guard container.contains(.layout) else { return }
        let layout = try container.nestedContainer(
            keyedBy: LayoutKeys.self,
            forKey: .layout
        )
        bsp =
            try layout.decodeIfPresent(
                BspParams.self,
                forKey: .bsp
            ) ?? BspParams()
        grid =
            try layout.decodeIfPresent(
                GridParams.self,
                forKey: .grid
            ) ?? GridParams()
        monocle =
            try layout.decodeIfPresent(
                MonocleParams.self,
                forKey: .monocle
            ) ?? MonocleParams()
        scrolling =
            try layout.decodeIfPresent(
                ScrollingParams.self,
                forKey: .scroll
            ) ?? ScrollingParams()
        stack =
            try layout.decodeIfPresent(
                StackParams.self,
                forKey: .stack
            ) ?? StackParams()
        track =
            try layout.decodeIfPresent(
                TrackParams.self,
                forKey: .track
            ) ?? TrackParams()
    }
}
