import Foundation

/// The focus trackers a report for a window in `space` overwrites,
/// read ahead of it (#3826).
struct FocusTrackers: Sendable {
    let space: SpaceID
    let focused: WindowID?
    let lastFocused: WindowID?
    let candidate: WindowID?
}

extension WorkspaceManager {
    func trackers(of id: SpaceID) -> FocusTrackers {
        FocusTrackers(
            space: id,
            focused: self[id]?.focused,
            lastFocused: lastFocused,
            candidate: focusReturnCandidate
        )
    }

    /// Puts `trackers` back; one that held nothing stays as the
    /// report left it, save the Space's own focus.
    mutating func restore(_ trackers: FocusTrackers) {
        withSpace(trackers.space) { $0.focused = trackers.focused }
        restoreFocusTrackers(
            lastFocused: trackers.lastFocused,
            candidate: trackers.candidate,
            spaceFocus: [:]
        )
    }
}
