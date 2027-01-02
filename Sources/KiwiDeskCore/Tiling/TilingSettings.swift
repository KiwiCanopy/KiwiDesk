import CoreGraphics
import Foundation

/// Tunable tiling parameters shared between profile files and Lua config
/// (AGENTS.md §5).
public struct TilingSettings: Sendable, Equatable {
    public var gapsGlobal = GapSetting()
    /// Space gap overrides (`gap.override[space_id]`).
    public var gapsOverride: [SpaceID: GapSetting] = [:]
    /// The minimum window size per layout (`min_window_size`,
    /// #2237); read through `minWindowSize(for:in:)`.
    public var minWindowSizes = MinWindowSizes()
    /// Space minimum window size overrides
    /// (`min_window_size_override[space_id]`, #2422); outranks
    /// the layout's value in `minWindowSize(for:in:)`.
    public var minWindowSizeOverride: [SpaceID: MinSize] = [:]
    /// Global magnitude (points) the catalog AUTHORS Grow/Shrink
    /// keybindings with (`resize.step`, #58). Layout math never
    /// reads this — the bound row's own literal delta drives an
    /// actual resize.
    public var resizeStep: CGFloat = 50
    /// Directional swap in cascade targets outer neighbor
    /// (`swap.skips_cascade`, #172).
    public var swapSkipsCascade = true
    /// Where an explicit float verb lands a window
    /// (`float_placement`); read only when one fires.
    public var floatPlacement: FloatPlacement = .center
    /// The size a centred float takes (`float_size`, #3554); nil
    /// keeps the derived size. Read only when a float is placed.
    public var floatSize: FloatSize?
    /// Scale float size proportionally on display change (#502,
    /// superseding #444/#493's keep-the-size). Read only by
    /// `FloatReanchor.target` at a display-crossing re-anchor,
    /// never by layout math — flipping it moves nothing. OFF keeps
    /// the exact pixel size and accepts the OS overflow (the
    /// narrow, technical ask — Lua-only, §2.7).
    public var floatScaleOnDisplayChange = true
    public var bsp = BspParams()
    public var stack = StackParams()
    public var scrolling = ScrollingParams()
    public var grid = GridParams()
    public var monocle = MonocleParams()
    public var track = TrackParams()
    /// The shelf both bars sit on (`kiwishelf.*`, #1517).
    public var kiwishelf = KiwiShelf()
    /// The App Bar's own style (`app_bar.*`); per layout,
    /// `LayoutAppBar` overrides it.
    public var appBarStyle = AppBarStyle()
    /// Space Bar overview settings (`space_bar.*`, #293).
    public var spaceBarStyle = SpaceBarStyle()

    /// Liquid Glass on the ⌃⌥K shortcuts panel. Profile-scoped
    /// beside the two bars so ONE Settings row writes all three
    /// leaves (#1307); the panel reads the active profile.
    /// Defaults ON with them (owner ruling 2026-09-10), so the
    /// row's "all three" reading is never false on a fresh setup.
    /// A shared leaf: the Space slide's plates read it too (#2524).
    public var shortcutPanelLiquidGlass = true
    /// Space spawn placement overrides (`placement.override[space_id]`).
    public var placementOverride: [SpaceID: SpawnPlacement] =
        [:]
    /// Focus ring appearance settings (`border.*`, #278).
    public var borderStyle = BorderStyle()
    /// Sticky window badge appearance (`sticky.*`, #414).
    public var stickyStyle = StickyStyle()
    /// Floating window badge appearance (`floating.*`, #429).
    public var floatingStyle = FloatingStyle()
    /// Pocket mark appearance (`pocket.*`, #2671).
    public var pocketStyle = PocketStyle()
    /// Directional Maximize's shares and anchor (`maximize.*`, #3062).
    public var maximize = MaximizeSettings()
    /// The tiling toggle's start values and ticks (#3008).
    public var tiling = TilingToggleSettings()
    /// The drag ghost's switch (`drag.ghost`).
    public var dragGhost = DragVisual.ghostDefault
    /// The drag drop zone's switch (`drag.drop_zone`).
    public var dragDropZone = DragVisual.dropZoneDefault
    /// Liquid Glass on the drag ghost's plate (#1620, #3583),
    /// written by the one Liquid Glass row beside the shelf's and
    /// the panel's (#1307); the drop zone draws none.
    public var dragLiquidGlass = true
    /// Per-trigger animation settings (`animations.*`).
    public var animations = AnimationSettings()
    /// Mouse drag resize mode for tiled windows.
    public var mouseResize: MouseResizeMode = .layout
    /// Mouse tracking and focus settings (`mouse.*`, #186).
    public var mouse = MouseSettings()
    /// Optional display icon per space (`space.icon[space_id]`, #68).
    public var spaceIcons: [SpaceID: String] = [:]
    /// The authored look these settings were last painted from
    /// (#1740), which Share credits while half of it is kept; nil
    /// after a pick of the user's own or a bundled look. Written by
    /// a pick (`ShelfLook.pick`) alone.
    public var lookOrigin: ShelfLook?
    /// The picture the worn look sets (#3478), written by a pick and
    /// a wear beside `lookOrigin`; never a `LookKeys` path, so it
    /// never changes whether a look reads applied.
    public var lookWallpaper: LookWallpaper?
    /// Each split screen number's areas as shares (#3517, #3647),
    /// keyed by its stored `C/N` (#3644); a number absent here is
    /// whole. Read in points only through `ScreenShares+Order`.
    public var displayAreas: [String: ScreenShares] = [:]

    public init() {}

    /// Drops every split of `count` screens: a forgotten
    /// arrangement (#3644 ▸ data-model ruling 7).
    public mutating func dropAreas(count: Int) {
        displayAreas = displayAreas.filter {
            ScreenSlotKey(parsing: $0.key)?.count != count
        }
    }
}
