import Foundation

/// Why a move on KiwiHub's Desktops side refuses a window, read at
/// the press so the panel names the verb's own reason (#3171). Core
/// names it; the GUI narrates it.
public enum OverviewMoveRefusal: Sendable, Equatable {
    case pocketed
    case fullScreenKeepsSpace(window: String)
    /// The window named is in that Space now.
    case alreadyIn(window: String)
    /// A membership write a sticky window refuses; KiwiHub gives a
    /// screen-sticky one the same sentence.
    case sticky
    /// Picture-in-picture or another extra window: KiwiHub only goes
    /// to one (#4525).
    case extraWindow
    /// Its Desktop is not shown now, and nothing here crosses
    /// Desktops (#4233): a window behind a full-screen Space, or one
    /// left by a Desktop switch under the open panel.
    case onAnotherDesktop
    /// No lineup for these screens shows the Space (#4472).
    case noLineup
}

extension KiwiCore {
    /// What `overviewMove` would refuse for `window` into `space`
    /// now: `move_to_space`'s gates in its own order, and an extra
    /// window, which the verb would move. It cues nothing, since
    /// KiwiHub stands over the window and shows the reason itself.
    /// The Space parse is left to the verb: its refusals draw no
    /// pill, and KiwiHub then says only that the window did not move.
    /// `lineup` is the one a follow would show (#4472).
    public func overviewMoveRefusal(
        _ window: WindowID,
        into space: SpaceID,
        follow: Bool,
        showing lineup: String? = nil
    ) -> OverviewMoveRefusal? {
        // First, so a drop of several windows learns it before any
        // of them moves.
        if let lineup,
            self.lineup(holding: space, named: lineup, in: lineupReadings)
                == nil
        {
            return .noLineup
        }
        guard let tracked = state.windows[window] else {
            return state.awayWindows[window].map(awayMoveRefusal)
        }
        // A pocket window that is out is on every Space, so it
        // answers as sticky.
        switch spaceMoveBlock(window) {
        case .pocketed: return .pocketed
        case .fullScreen:
            return .fullScreenKeepsSpace(window: windowTitle(window))
        case nil: break
        }
        if tracked.isExtraWindow { return .extraWindow }
        if isOnAnotherDesktop(window) { return .onAnotherDesktop }
        let landing = landingDisplay(of: space, origin: .act(in: actArea))
        if stickyMoveBlock(window, to: space, landingOn: landing) != nil {
            return .sticky
        }
        return state.workspaces.space(of: window) == space
            && ownSpaceRefuses(space, follow: follow, showing: lineup)
            ? .alreadyIn(window: windowTitle(window)) : nil
    }

    /// A filed window's: its own full-screen Space, else its Desktop.
    private func awayMoveRefusal(_ away: AwayWindow) -> OverviewMoveRefusal {
        guard awayIsFullScreen(away, in: desktopMemory.readDesktops())
        else { return .onAnotherDesktop }
        return .fullScreenKeepsSpace(
            window: away.title.isEmpty ? away.appName : away.title
        )
    }
}
