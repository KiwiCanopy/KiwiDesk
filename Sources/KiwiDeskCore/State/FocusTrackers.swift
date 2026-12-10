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
}
