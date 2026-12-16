import Foundation

/// The focus trackers a report for a window in `space` overwrites,
/// read ahead of it (#3826).
struct FocusTrackers: Sendable {
    let space: SpaceID
    private(set) var focused: WindowID?
    private(set) var lastFocused: WindowID?
    private(set) var candidate: WindowID?

    /// Follows a native-tab re-key.
    mutating func rekey(old: WindowID, new: WindowID) {
        if focused == old { focused = new }
        if lastFocused == old { lastFocused = new }
        if candidate == old { candidate = new }
    }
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
}
