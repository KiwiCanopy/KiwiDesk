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
            !raiseCrossesDesktops(key)
        else { return intended }
        return key
    }

    /// Re-asserts `restoreTarget` over `id`'s report: the trackers, then
    /// a DIRECT, unstamped raise, since the app took key focus and no
    /// sequence's closing re-assert will. Answers the window
    /// re-asserted, `intended` untouched where it is the report, or nil
    /// — nothing done, the report honored — where the raise would
    /// switch Desktops (#1345). The one door a distrust puts the focus
    /// back through (#3857).
    func reassertOverReport(
        _ id: WindowID,
        intended: WindowID,
        _ effects: AppliedEffects
    ) -> WindowID? {
        guard intended != id else { return intended }
        let target = restoreTarget(intended, undoing: id)
        guard !reassertCrossesDesktops(target, against: id) else {
            return nil
        }
        refocusTrackers(on: target, intended: intended, undoing: id, effects)
        if let window = state.windows[target],
            let element = eventLoop.element(for: target)
        {
            AXHelper.raise(element, pid: window.pid)
        }
        return target
    }

    /// The trackers for a re-assert of `target` over `id`'s report.
    /// The anchor takes a focus write; a newer key undoes the report
    /// in whichever Space took it and names `target` the key, uncounted,
    /// so its record and its follow stand.
    private func refocusTrackers(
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
    /// The newer-key record while it stands, nil once stale.
    var newerRecord: RaiseHandBack.NewerKey? {
        newerKey == nil ? nil : raiseHandBack.newerKey
    }

    /// Whether a desktop hand-over begun with `anchor` focused and
    /// `record` standing still stands. A report macOS sent since, even
    /// for the app already in front or a re-pick of the same window,
    /// is the user's pick (#3857); a record that only went stale picks
    /// nothing.
    func desktopYieldStands(
        anchor: WindowID?,
        record: RaiseHandBack.NewerKey?
    ) -> Bool {
        guard focusedWindowID == anchor else { return false }
        let now = newerRecord
        return now == nil || now == record
    }
}
