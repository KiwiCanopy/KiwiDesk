import Foundation

/// Which size limit refused (part of) an interactive resize
/// (#933) — the structure the cues render, and what the test
/// seam (`BorderManager.onResizeRefusal`) observes, since the
/// drawn cues are display-gated and invisible headless.
///
/// **A case carries everything the drawing decides from**
/// (#1258), so a test at the seam reads what a user would see.
enum ResizeRefusal: Equatable {
    /// A shrink stopped at the resized window's own effective
    /// minimum. `appBound` says WHICH term of that minimum won
    /// (#1261): false for the configured `min_window_size`,
    /// true for the window's learned app-enforced floor above
    /// it.
    case ownMinimum(WindowID, axis: String, appBound: Bool)
    /// A grow stopped where `anchor` — a neighboring window —
    /// would drop below ITS effective minimum; `appBound` is the
    /// ANCHOR's verdict, since the anchor is the window whose
    /// floor bound. `anchorApp` is the anchor's app name, since
    /// the anchor may be hidden (overflow) while the trier's
    /// pill shows; empty where none is known (#3067).
    case neighborMinimum(
        anchor: WindowID,
        focused: WindowID,
        axis: String,
        appBound: Bool,
        anchorApp: String
    )
    /// A grow stopped at the resized window's own learned
    /// app-enforced maximum (#1055) — the app refuses to get
    /// bigger, so growing the slot further only overshoots — or
    /// against the region a float may occupy (#1091) or a Grid
    /// cell already filling the axis (#2707), which the wording
    /// tells apart and no consumer acts on.
    case ownMaximum(WindowID, axis: String, atBoundary: Bool)
    /// A shrink of a Scrolling slot whose row stretches to fill the
    /// screen whatever the slot is (#4619).
    case rowFillsScreen(WindowID, axis: String)
    /// A press stopped at the largest or smallest share the ratio or
    /// weight it moves can give (#3643): a BSP split's 0.1/0.9 bound,
    /// or Stack's and Track's weight range, with the windows above
    /// their floors. `grows` is the press's sign, not the ratio's
    /// motion.
    case ratioLimit(WindowID, axis: String, grows: Bool)
    /// The zone the focused window sits in has no parameter on
    /// the asked axis at all (#1255) — a horizontal master zone
    /// divides widths, so a height press has nothing to move.
    /// Not a limit reached: a limit that does not exist.
    case noAxisHere(WindowID, axis: String)
    /// The group the asked axis divides holds ONE member
    /// (#1258) — a stack column, a track, a track set, a bsp
    /// space of one, a pile that answers to no ratio. The
    /// parameter exists and there is nothing to move it
    /// against, which is why this is not `noAxisHere`: that one
    /// says the OTHER axis divides, and here the count is the
    /// reason rather than the arrangement.
    ///
    /// `otherAxisDivides` rides the case rather than the
    /// renderer's argument list because a caller answers it
    /// from its own partition, and five callers answering
    /// invisibly is how a sentence pointing at an axis that
    /// divides nothing shipped twice. Here a test reads the
    /// verdict.
    case nothingToDivide(WindowID, otherAxisDivides: Bool)
    /// A Grid shrink where the cell already fills `axis` (#2707):
    /// no other row or column takes the space it would free.
    case gridNoOtherTrack(WindowID, axis: String)
    /// The space's layout has no resizing at all (#1255) —
    /// monocle and grid, the floating layout having left the
    /// set with #1184. The most reachable refusal there is, and
    /// until now the one cued by sound alone.
    case layoutHasNoResize(WindowID)
    /// The focused window is in native full screen (#1298): it
    /// fills a macOS Space of its own (#670), so no layout
    /// places it. A fact about the WINDOW, whatever the layout.
    case windowIsFullscreen(WindowID)
    /// A float-move verb on a native-full-screen focus (#3007): the
    /// fact `windowIsFullscreen` states, in a sentence true of a
    /// move.
    case fullscreenCannotMove(WindowID)
    /// A float-move verb on a tiled focus (#3007): the layout places
    /// it, and the verb never floats it.
    case moveNeedsFloat(WindowID)
    /// `move_floating` stopped at its reach (#2972, #3163), going
    /// `direction`. A wall reached, so it bumps the way it was going.
    case moveAtBoundary(WindowID, direction: Direction)
}

extension ResizeRefusal {
    /// The window the gesture was about — the one that bumps,
    /// and the one a pill lands on. For `neighborMinimum` that
    /// is the TRIER; its anchor wears a second pill of its own
    /// (#435: the window that cannot move is marked, and the
    /// trier is told why nothing happened).
    var window: WindowID {
        switch self {
        case .ownMinimum(let id, _, _), .ownMaximum(let id, _, _),
            .ratioLimit(let id, _, _), .rowFillsScreen(let id, _),
            .noAxisHere(let id, _), .nothingToDivide(let id, _),
            .gridNoOtherTrack(let id, _), .layoutHasNoResize(let id),
            .windowIsFullscreen(let id),
            .fullscreenCannotMove(let id), .moveNeedsFloat(let id),
            .moveAtBoundary(let id, _):
            id
        case .neighborMinimum(_, let focused, _, _, _):
            focused
        }
    }

    /// The axis the gesture asked for, where the refusal knows
    /// it. `layoutHasNoResize`, `windowIsFullscreen` and
    /// `nothingToDivide` do not: the first two refuse every axis
    /// and the third names none.
    var axis: String? {
        switch self {
        case .ownMinimum(_, let axis, _), .ownMaximum(_, let axis, _),
            .ratioLimit(_, let axis, _), .rowFillsScreen(_, let axis),
            .noAxisHere(_, let axis), .gridNoOtherTrack(_, let axis):
            axis
        case .neighborMinimum(_, _, let axis, _, _):
            axis
        case .moveAtBoundary(_, let direction):
            direction == .left || direction == .right ? "x" : "y"
        case .nothingToDivide, .layoutHasNoResize,
            .windowIsFullscreen, .fullscreenCannotMove,
            .moveNeedsFloat:
            nil
        }
    }

    /// Which way the focus ring rubber-bands (#436), or nil
    /// where it does not: a limit REACHED bumps — the gesture
    /// hit a wall — while a limit that does not exist has no
    /// wall to bounce off.
    ///
    /// ONE property, never a `bumps` flag beside `axis`: a case that
    /// bumps but names no axis drops the rubber-band silently (#1258).
    var bumpDirection: Direction? {
        switch self {
        case .ownMinimum(_, let axis, _), .ownMaximum(_, let axis, _),
            .ratioLimit(_, let axis, _), .rowFillsScreen(_, let axis):
            axis == "y" ? .down : .right
        case .neighborMinimum(_, _, let axis, _, _):
            axis == "y" ? .down : .right
        case .moveAtBoundary(_, let direction):
            direction
        case .noAxisHere, .nothingToDivide, .gridNoOtherTrack,
            .layoutHasNoResize, .windowIsFullscreen,
            .fullscreenCannotMove, .moveNeedsFloat:
            nil
        }
    }
}
