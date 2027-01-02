import CoreGraphics
import Foundation

/// Pure function layout algorithm from flat window array to geometry.
public protocol LayoutSystem: Sendable {
    /// Computes frames for tiled windows inside context bounds.
    func calculateGeometry(
        for windows: [WindowID],
        in context: LayoutContext
    ) -> [WindowID: CGRect]
}

/// Gap configuration with outer edge gaps and inner inter-window gaps.
public struct Gaps: Sendable, Equatable, Codable {
    public struct Outer: Sendable, Equatable, Codable {
        public var top: CGFloat
        public var bottom: CGFloat
        public var left: CGFloat
        public var right: CGFloat

        public init(
            top: CGFloat = 10,
            bottom: CGFloat = 10,
            left: CGFloat = 10,
            right: CGFloat = 10
        ) {
            self.top = top
            self.bottom = bottom
            self.left = left
            self.right = right
        }
    }

    public struct Inner: Sendable, Equatable, Codable {
        /// Gap between side-by-side windows (columns).
        public var horizontal: CGFloat
        /// Gap between stacked windows (rows).
        public var vertical: CGFloat

        /// The 10 pt default couples to `BorderStyle.width` (5):
        /// two neighbouring rings each reach their width into this
        /// gap, so 2 × 5 fills it without overlap. Lowering it
        /// silently invalidates that rationale — revisit the width
        /// default and its docs together.
        public init(
            horizontal: CGFloat = 10,
            vertical: CGFloat = 10
        ) {
            self.horizontal = horizontal
            self.vertical = vertical
        }
    }

    public var outer: Outer
    public var inner: Inner

    public init(outer: Outer = Outer(), inner: Inner = Inner()) {
        self.outer = outer
        self.inner = inner
    }

    /// One value for all six gaps (`set_gap_global`).
    public static func uniform(_ value: CGFloat) -> Gaps {
        Gaps(
            outer: Outer(
                top: value,
                bottom: value,
                left: value,
                right: value
            ),
            inner: Inner(horizontal: value, vertical: value)
        )
    }
}

/// Geometry and parameters context for layout calculation.
public struct LayoutContext: Sendable {
    /// Usable screen area in layout coordinates.
    public var bounds: CGRect
    /// Resolved gaps for this space (override > global).
    public var gaps: Gaps
    /// Focused window or pan anchor (#431, #881).
    public var focused: WindowID?
    /// The layout's minimum window size, resolved for this Space
    /// (`TilingSettings.minWindowSize(for:in:)`, #2237).
    public var minWindowSize: MinSize
    /// Stack column share per window (#67).
    public var stackWeights: [WindowID: Double]
    /// Each window's length along its run (`Space.runSizes`,
    /// #2709).
    public var runSizes: [WindowID: RunSize] = [:]
    /// Viewport offset and anchor slot from last scrolling tile (#66, #966).
    public var scrollRest: ScrollRest?
    /// The offset the fingers hold a Scrolling row at (#4515).
    var heldScrollOffset: CGFloat?
    /// Scrolling's shared columns (`Space.sharedColumns`, #4619).
    public var sharedColumns: [WindowID: ColumnID] = [:]
    /// The members each stand-in of a `ScrollRow` speaks for.
    var columnMembers: [WindowID: [WindowID]] = [:]
    /// Track layout break markers (#128).
    public var trackBreaks: Set<WindowID>
    /// Where each Stack zone's or Track track's run rests
    /// (`Space.runHeads`, `Space.runTails`, #2235).
    public var runHeads: Set<WindowID>
    public var runTails: Set<WindowID>
    /// Track column weights (#128).
    public var trackWeights: [WindowID: Double]
    /// Sticky windows exempt from overlap piling (#414). May
    /// contain ids not in the passed window array (floating
    /// stickies); layouts only test membership against the ids
    /// they were handed, so the over-approximation is harmless.
    public var sticky: Set<WindowID>
    /// Screen neighbor topology for clamping and park corners (#878, #881).
    public var screenNeighbors: ScreenNeighbors
    /// The screen's visible bounds with no shelf carved off: where
    /// a layout parks, the frame the stash parks against and
    /// `looksStashed` judges (#881, #2235). Nil off the engine's
    /// own build, which parks against `bounds`.
    public var parkBounds: CGRect?
    /// App-enforced size bounds confirmed by engine (#677).
    public var sizeBounds: [WindowID: EffectiveSizeBound]
    /// Tiled-sticky travelers drawn here from another Space
    /// (#431): the plate floor reads theirs as the setting (#944).
    public var travelers: Set<WindowID> = []
    /// The plated window that opens over its cell (#3808): the
    /// Space's focus while it holds the global focus, else none.
    public var plateOpener: WindowID?
    /// Where the opener stood open last pass, with the cell it
    /// opened from: an open window stays put while its cell does
    /// (#3808).
    public var plateOpened: PlateOpening.Kept?

    /// Bypasses the GENERALIZED size-bound arm on a forced,
    /// explicit-apply pass (#1055, owner ruling 2026-08-28) — an
    /// explicit set past a corroborated bound genuinely re-asks
    /// the app once. The probe self-terminates: the refusal it
    /// observes mints the exact entry the next un-forced pass
    /// consumes.
    public var probesBeyondBounds = false

    public var bsp: BspParams
    /// BSP's per-split ratios (#3672), over `bsp`'s shared ones.
    public var bspSplits = BspSplitRatios()
    public var stack: StackParams
    public var scrolling: ScrollingParams
    public var grid: GridParams
    public var monocle: MonocleParams
    public var track: TrackParams

    public init(
        bounds: CGRect,
        gaps: Gaps = Gaps(),
        focused: WindowID? = nil,
        minWindowSize: MinSize = 300,
        stackWeights: [WindowID: Double] = [:],
        scrollRest: ScrollRest? = nil,
        trackBreaks: Set<WindowID> = [],
        runHeads: Set<WindowID> = [],
        runTails: Set<WindowID> = [],
        trackWeights: [WindowID: Double] = [:],
        sticky: Set<WindowID> = [],
        screenNeighbors: ScreenNeighbors = ScreenNeighbors(),
        sizeBounds: [WindowID: EffectiveSizeBound] = [:],
        bsp: BspParams = BspParams(),
        stack: StackParams = StackParams(),
        scrolling: ScrollingParams = ScrollingParams(),
        grid: GridParams = GridParams(),
        monocle: MonocleParams = MonocleParams(),
        track: TrackParams = TrackParams()
    ) {
        self.bounds = bounds
        self.gaps = gaps
        self.focused = focused
        self.minWindowSize = minWindowSize
        self.stackWeights = stackWeights
        self.scrollRest = scrollRest
        self.trackBreaks = trackBreaks
        self.runHeads = runHeads
        self.runTails = runTails
        self.trackWeights = trackWeights
        self.sticky = sticky
        self.screenNeighbors = screenNeighbors
        self.sizeBounds = sizeBounds
        self.bsp = bsp
        self.stack = stack
        self.scrolling = scrolling
        self.grid = grid
        self.monocle = monocle
        self.track = track
    }

    /// Screen bounds inset by the per-edge outer gaps.
    public var usable: CGRect { Self.usable(bounds, outer: gaps.outer) }

    /// `bounds` inset by `outer` — the one carve, shared with a
    /// reader that has no context to build (#1382).
    public static func usable(
        _ bounds: CGRect,
        outer: Gaps.Outer
    ) -> CGRect {
        CGRect(
            x: bounds.minX + outer.left,
            y: bounds.minY + outer.top,
            width: bounds.width - outer.left - outer.right,
            height: bounds.height - outer.top - outer.bottom
        )
    }
}
