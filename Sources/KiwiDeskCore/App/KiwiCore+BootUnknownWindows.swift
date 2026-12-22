import Foundation

extension KiwiCore {
    /// Files a window up before the boot scan that the session
    /// does not know (`StateSnapshot.filedWindows`) in the Space
    /// the replay restored: the scan filed it in the Space active
    /// then (#3840, #3852). Run ahead of the boot tail's follow,
    /// which reads this filing; the stand-downs are
    /// accessibility-boot-replay.md's.
    func fileUnknownWindowsInFront(unnamedBy snapshot: StateSnapshot) {
        guard let front = state.workspaces.activeSpace else { return }
        let known = snapshot.filedWindows
        for window in state.windows.all where !known.contains(window.id) {
            guard let home = state.workspaces.space(of: window.id),
                home != front,
                home != state.appRuleSpace(of: window),
                window.stickyScope == .none,
                spaceMoveBlock(window.id) == nil,
                !state.crossSession.mayStillPair(app: window.appBundleID)
            else { continue }
            fileMembership(
                window.id,
                into: front,
                from: home,
                restoring: true
            )
        }
    }
}
