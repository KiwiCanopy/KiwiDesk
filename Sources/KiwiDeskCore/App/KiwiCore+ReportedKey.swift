import Foundation

/// A focus KiwiDesk puts back reads what macOS reported first
/// (#3857): a window the user reached outside the anchor since
/// KiwiDesk last set the focus — a ⌘Tab into another shown area,
/// its follow still pending — keeps it.
extension KiwiCore {
    /// The window a distrust or a hand-back gives the focus to: the
    /// newer key, never the report being undone, else `intended`,
    /// which stands where it is that report.
    func restoreTarget(
        _ intended: WindowID,
        undoing id: WindowID? = nil
    ) -> WindowID {
        guard intended != id, let key = newerKey, key != id else {
            return intended
        }
        return key
    }

    /// The trackers for a re-assert of `target` over `id`'s report.
    /// The anchor takes a focus write; a newer key keeps the active
    /// Space's focus and its own record, so its follow still runs.
    func refocusTrackers(
        on target: WindowID,
        intended: WindowID,
        undoing id: WindowID,
        _ effects: AppliedEffects
    ) {
        guard target == intended else {
            revertFocusEcho(of: id, effects)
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
    /// for the app already in front, is the user's pick (#3857).
    func desktopYieldStands(
        anchor: WindowID?,
        key: WindowID?
    ) -> Bool {
        focusedWindowID == anchor && newerKey == key
    }
}
