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

    /// Whether more than one tile shares the screen, so KiwiVision's
    /// maximize has something to fill over (#3064).
    public var showsSeveralTiles: Bool {
        switch self {
        case .bsp, .stack, .scrolling, .grid, .track: return true
        case .monocle, .floating: return false
        }
    }
}
