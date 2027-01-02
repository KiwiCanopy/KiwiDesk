import CoreGraphics
import Foundation

/// The schemas `ChangedSettings` reads the exported log's header
/// against: each root as its own encoder writes it, with every value
/// the encoder leaves out while unset filled in. A value missing here
/// prints as a count (`LogHeaderPrivacyTests` ▸ `settersPrintInFull`).
/// A kept leaf finds its Space through `spaceMapPaths`, off the same
/// filled settings.
extension KiwiCore {
    static let headerSchemas: [String: JSONValue] = headerDefaults.merging([
        KeepRoot.settings: TilingSettings.headerSchema,
        KeepRoot.appWide: AppWideSettings.headerSchema,
    ]) { $1 }
}

extension AppWideSettings {
    /// A map keyed by the user's own names is an empty one: counted.
    fileprivate static let headerSchema = openKeyed.reduce(
        filled.groupsJSON
    ) {
        KeepPointer.setting(.object([:]), at: Array($1), in: $0)
    }
}

extension TilingSettings {
    fileprivate static let headerSchema: JSONValue = {
        var root = filled.keepJSON ?? .object([:])
        // Text a user or another author wrote, a picture's name and a
        // font's.
        for path in [
            ["look_origin"], ["look_wallpaper"],
            ["kiwishelf", "font_family"],
        ] {
            root = KeepPointer.setting(
                .string(ChangedSettings.userText),
                at: path,
                in: root
            )
        }
        return root
    }()

    /// The paths of the maps keyed by a Space's id, read off the encoder
    /// as the group a rename moves (#4487). A Space may be named like a
    /// group, so its place in a path is known by the map alone.
    static let spaceMapPaths: Set<[String]> = {
        var renamed = filled
        renamed.renameSpace(
            from: SpaceID(ChangedSettings.anySpace),
            to: SpaceID(ChangedSettings.anySpace + "'")
        )
        return Set(
            KeepPointer.diff(filled.keepJSON, renamed.keepJSON).compactMap {
                path in
                path.firstIndex(of: ChangedSettings.anySpace).map {
                    Array(path[..<$0])
                }
            }
        )
    }()

    private static let filled: TilingSettings = {
        let space = SpaceID(ChangedSettings.anySpace)
        let screen = ChangedSettings.anyScreen
        var settings = TilingSettings()
        settings.gapsGlobal.border = .init(outer: true, inner: true)
        settings.gapsOverride[space] = settings.gapsGlobal
        settings.minWindowSizeOverride[space] = .square(100)
        settings.placementOverride[space] = .last
        settings.spaceIcons[space] = ChangedSettings.userText
        settings.floatSize = FloatSize(width: 1, height: 1)
        settings.displayAreas[screen] = ScreenShares(areas: [
            ScreenArea(
                id: 0,
                x: 0,
                y: 0,
                w: 1,
                h: 1,
                name: ChangedSettings.userText
            )
        ])
        settings.tiling.start = true
        settings.tiling.startOverride[space] = true
        settings.tiling.offHidesBorders = true
        settings.tiling.offHidesBars = true
        settings.maximize.shareOverride[space] = MaximizeShareOverride(
            height: .fraction(1),
            width: .fraction(1)
        )
        settings.maximize.anchorOverride[space] =
            settings.maximize.anchor
            .laptop
        settings.fillBars(screen: screen)
        settings.fillLayouts(space: space)
        return settings
    }()

    private mutating func fillBars(screen: String) {
        appBarStyle.edgeOverride[screen] = .top
        spaceBarStyle.edgeOverride[screen] = .top
        spaceBarStyle.visibilityOverride[screen] = .always
        kiwishelf.pocketEdgeOverride[screen] = .top
        var bar = LayoutAppBar()
        bar.visibilityOverride[screen] = .always
        bar.activeIndicator = appBarStyle.activeIndicator
        bar.titleCap = 1
        bar.groupAdjacentWindows = true
        monocle.appBar = bar
        scrolling.appBar = bar
    }

    private mutating func fillLayouts(space: SpaceID) {
        var bsp = BspOverride()
        bsp.strategy = self.bsp.strategy
        bsp.splitRatioH = 0.5
        bsp.splitRatioV = 0.5
        self.bsp.override[space] = bsp
        var stack = StackOverride()
        stack.masterCount = 1
        stack.masterRatio = 0.5
        stack.masterOrientation = self.stack.masterOrientation
        stack.stackPosition = self.stack.stackPosition
        self.stack.override[space] = stack
        var scrolling = ScrollingOverride()
        scrolling.slotSize = .auto
        scrolling.anchor = self.scrolling.anchor
        scrolling.orientation = self.scrolling.orientation
        self.scrolling.override[space] = scrolling
        var grid = GridOverride()
        grid.type = self.grid.type
        grid.fillEmptyCells = true
        grid.splitDirection = self.grid.splitDirection
        grid.columns = 1
        grid.rows = 1
        grid.autoSize = true
        grid.columnWeights = [1]
        grid.rowWeights = [1]
        self.grid.override[space] = grid
        self.grid.columnWeights = [1]
        self.grid.rowWeights = [1]
        var monocle = MonocleOverride()
        monocle.orientation = self.monocle.orientation
        self.monocle.override[space] = monocle
        var track = TrackOverride()
        track.axis = self.track.axis
        track.autoTracks = true
        track.limit = 1
        self.track.override[space] = track
    }
}
