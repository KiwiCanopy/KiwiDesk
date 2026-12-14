import Foundation

/// A focus KiwiDesk puts back reads what macOS reported first
/// (#3857): a window the user reached outside the anchor since
/// KiwiDesk last set the focus — a ⌘Tab into another shown area,
/// its follow still pending — keeps it.
extension KiwiCore {
    /// The window a distrust or a hand-back gives the focus to: the
    /// newer key, never the report being undone nor one whose raise
    /// would switch Desktops, else `intended`, which stands where it
    /// is that report.
    func restoreTarget(
        _ intended: WindowID,
        undoing id: WindowID? = nil
    ) -> WindowID {
        guard intended != id, let key = newerKey, key != id,
            !(id.map { reassertCrossesDesktops(key, against: $0) } ?? false)
        else { return intended }
        return key
    }

    /// The trackers for a re-assert of `target` over `id`'s report.
    /// The anchor takes a focus write; a newer key undoes the report
    /// in whichever Space took it and names `target` the key, uncounted,
    /// so its record and its follow stand.
    func refocusTrackers(
        on target: WindowID,
        intended: WindowID,
        undoing id: WindowID,
        _ effects: AppliedEffects
    ) {
        guard target == intended else {
            undoReport(of: id, effects)
            guard let space = state.workspaces.activeSpace else { return }
            let now = state.workspaces.trackers(of: space)
            state.workspaces.restore(
                FocusTrackers(
                    space: space,
                    focused: now.focused,
                    lastFocused: target,
                    candidate: now.candidate
                )
            )
            return
        }
        if let space = state.workspaces.space(of: intended) {
            state.workspaces.focus(intended, in: space)
        }
    }
}

extension KiwiCore {
    /// Whether a desktop hand-over begun with `anchor` focused and
    /// `key` recorded still stands. A report macOS sent since, even
    /// for the app already in front, is the user's pick (#3857); a
    /// record that only went stale picks nothing.
    func desktopYieldStands(
        anchor: WindowID?,
        key: WindowID?
    ) -> Bool {
        guard focusedWindowID == anchor else { return false }
        return newerKey == nil || newerKey == key
    }
}
