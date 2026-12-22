/// What each layout can do, one exhaustive switch per question
/// (#4017): a new layout answers every one, never inheriting a
/// `default:` or falling outside an `==` list.
extension LayoutMode {
    /// True if layout output depends on focused window.
    public var isFocusDriven: Bool {
        switch self {
        case .scrolling, .monocle: return true
        case .bsp, .stack, .grid, .track, .floating: return false
        }
    }

    /// True if focus move defers AX raise until animations settle
    /// (#143).
    public var defersFocusRaise: Bool {
        switch self {
        case .scrolling: return true
        case .bsp, .stack, .grid, .track, .monocle, .floating:
            return false
        }
    }

    /// Whether a pass takes the inward post-pass that places a
    /// floor's residue — the question a scrolled run's park keep
    /// asks too (#2235, `SplitOverflow`).
    public var movesFloorsInward: Bool {
        switch self {
        case .bsp, .stack: return true
        case .scrolling, .grid, .track, .monocle, .floating:
            return false
        }
    }

    /// Whether a horizontal scroll slides the row with the fingers
    /// rather than stepping the focus (#3200).
    public var slidesAsRow: Bool {
        switch self {
        case .scrolling, .monocle: return true
        case .bsp, .stack, .grid, .track, .floating: return false
        }
    }

    /// Whether the windows lie as one row in array order, so a
    /// window entering from the side meets an end of it (#4017).
    public var ordersAsRow: Bool {
        switch self {
        case .scrolling, .monocle: return true
        case .bsp, .stack, .grid, .track, .floating: return false
        }
    }

    /// Whether a focus key past the edge wraps by a geometric
    /// search, the array-order layouts wrapping in their own steps
    /// (#2493).
    public var wrapsGeometrically: Bool {
        switch self {
        case .bsp, .stack, .grid: return true
        case .scrolling, .monocle, .track, .floating: return false
        }
    }

    /// Whether more than one tile shares the screen, so KiwiVision's
    /// maximize has something to fill over (#3064).
    public var showsSeveralTiles: Bool {
        switch self {
        case .bsp, .stack, .scrolling, .grid, .track: return true
        case .monocle, .floating: return false
        }
    }
}
