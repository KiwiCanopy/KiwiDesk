import CoreGraphics

/// One Space as the Space overview draws it (#4528): where each of
/// its windows is, or would be with another window focused. What
/// the Space is called and which windows it lists are
/// `DesktopOverview`'s. Frames are AX coordinates (y grows down).
public struct SpaceDesk: Sendable, Equatable {
    /// Where the picture has a window.
    public enum Place: Sendable, Equatable {
        case shown(CGRect)
        /// Parked, a cell plate in its cell (#3808).
        case plate(CGRect)
        /// Hidden by the layout: behind a run's "+n", or beneath
        /// Monocle's shown window.
        case behind
    }

    public struct Window: Sendable, Equatable, Identifiable {
        public let id: WindowID
        public let place: Place
        public let floating: Bool
        /// Its size in the state: a hidden Space's window, and one a
        /// what-if moves, keeps it while `place` has another (#4576).
        public let size: CGSize
        /// Core's own: which window has the focus is
        /// `DesktopOverview`'s answer.
        let focused: Bool
        /// Which of its edges is before it and which after; nil
        /// where nothing is next to it.
        public var flow: DropFlow?
    }

    let space: SpaceID
    /// The rect the picture maps: the Space's area of its screen,
    /// below the menu bar. A Scrolling row runs past its sides, and
    /// a vertical row's end window past its top or bottom: clip it.
    public let bounds: CGRect
    /// Back to front: the tiles in row order, a maximized one last of
    /// them, then the floats, the focused window last.
    public let windows: [Window]
    /// One per end that hides windows, nearest the edge first, so a
    /// step past the anchor takes the mark's first. Monocle has
    /// none: its count is its `behind` windows.
    public let marks: [OverflowMark]
}
