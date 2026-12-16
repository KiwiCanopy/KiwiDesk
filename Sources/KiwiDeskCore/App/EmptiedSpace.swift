import Foundation

/// A removal that left the active Space with nothing to focus, and
/// the report macOS follows it with (#3932).
struct EmptiedSpace {
    /// When KiwiDesk saw the removal.
    let at: Date
    /// `WorkspaceManager.keyWrites` then: KiwiDesk setting the focus
    /// or the Space since ends the record.
    let keyWrites: Int
    /// The windows there were: one made since is an app opening it,
    /// not macOS falling back to it.
    var known: Set<WindowID>
    /// The desktop was handed the key; once per removal.
    var yielded = false

    /// An honored report for a hidden window, its follow pending, and
    /// the trackers it overwrote.
    struct Followed {
        var window: WindowID
        var before: FocusTrackers
        let at: Date
        /// As the record's: whether KiwiDesk set the focus since.
        let keyWrites: Int
    }
}

extension DesktopYield {
    /// Follows a native-tab re-key.
    func rekey(old: WindowID, new: WindowID) {
        if handOver.owed?.window == old { handOver.owed?.window = new }
        if emptied?.known.contains(old) == true {
            emptied?.known.insert(new)
        }
        if followed?.window == old { followed?.window = new }
        followed?.before.rekey(old: old, new: new)
    }
}

/// Closing the last window of a Space keeps the user there (#3932).
/// macOS gives the front to another app by itself, and that app's
/// report for a hidden window is no switch of the user's: it is
/// dropped and the desktop takes the key. A window still shown on
/// another screen or area keeps it.
extension KiwiCore {
    /// How long after the removal a report is macOS's fallback. The
    /// slowest reported came 1.96 s after its close (#3932).
    static let emptiedSpaceWindow: TimeInterval = 3.0

    /// How far a report can run ahead of the removal it follows from:
    /// up to 0.06 s measured on a ⌘Q (2026-12-16). Short, since a
    /// ⌘Tab off an app that is slow to quit has the same shape.
    static let emptiedSpaceLead: TimeInterval = 0.15

    /// The dwell before a focus on a hidden Space's window switches
    /// to it (`scheduleFocusFollow`).
    static let focusFollowDwell: TimeInterval = 0.25

    /// Arms the record for a removal whose return has nothing to
    /// raise; `pid` owned the window. A focus reported ahead of the
    /// removal is macOS's pick, taken back here, or it stands and
    /// nothing is armed: its app may report it again.
    func noteEmptiedSpace(closing pid: pid_t?) {
        guard activeSpace != nil, focusedWindowID == nil else { return }
        let report = desktopYield.followed
        desktopYield.followed = nil
        let early = ranAhead(report, ofClosing: pid) ? report : nil
        guard early != nil || (newerKey == nil && !followPending(report))
        else { return }
        desktopYield.emptied = EmptiedSpace(
            at: wallClock(),
            keyWrites: state.workspaces.keyWrites,
            known: Set(state.windows.all.map(\.id))
        )
        holdKeyStampGate()
        if let early { takeBack(early) }
    }

    /// An app exit folded ahead of its windows' removals, which then
    /// carry no focus loss: the same record.
    func noteEmptiedSpace(afterExit event: KiwiEvent) {
        guard case .appTerminated(let pid) = event,
            desktopYield.exitingFocus == pid
        else { return }
        desktopYield.exitingFocus = nil
        guard
            !eventLoop.closeReturnRaiseStandsDown(
                after: event,
                departedWithDesktop: false,
                movedWithoutFocus: false
            )
        else { return }
        noteEmptiedSpace(closing: pid)
    }

    /// Ends the record at an honored report, whoever made it, and
    /// keeps one for a hidden window in case the removal it follows
    /// from is still on its way.
    func noteHonoredReport(_ id: WindowID, _ effects: AppliedEffects) {
        desktopYield.emptied = nil
        let last = desktopYield.followed
        desktopYield.followed = nil
        guard let before = effects.trackersBefore, isHiddenWindow(id)
        else { return }
        let now = wallClock()
        let writes = state.workspaces.keyWrites
        // A later report finds the trackers an earlier one wrote; the
        // undo needs those ahead of both, and a duplicate is no newer.
        let first = last.flatMap { $0.keyWrites == writes ? $0 : nil }
        if let first, first.window == id {
            desktopYield.followed = first
            return
        }
        // Of two windows in two hidden Spaces, the first one's Space
        // keeps it as its focus: it decides only the next visit.
        desktopYield.followed = .init(
            window: id,
            before: FocusTrackers(
                space: before.space,
                focused: first?.before.space == before.space
                    ? first?.before.focused : before.focused,
                lastFocused: first == nil
                    ? before.lastFocused : first?.before.lastFocused,
                candidate: first == nil
                    ? before.candidate : first?.before.candidate
            ),
            at: now,
            keyWrites: writes
        )
        // A press between this report and the removal must be seen.
        holdKeyStampGate()
    }

    /// Drops the report of a window hidden in another Space behind
    /// the removal, and hands the key to the desktop once. Every
    /// later one until the record ends is dropped too, since an app
    /// can report twice.
    func consumeEmptiedSpaceReport(
        _ id: WindowID,
        effects: AppliedEffects,
        now: Date
    ) -> Bool {
        guard let record = desktopYield.emptied else { return false }
        guard emptiedSpaceLiveFor() != nil,
            record.keyWrites == state.workspaces.keyWrites,
            lastDesktopSwitch < record.at,
            !userPressed(since: record.at, now: now)
        else {
            desktopYield.emptied = nil
            return false
        }
        guard record.known.contains(id), isHiddenWindow(id),
            !ownFrontIntended(id, now: now),
            (selfRaiseStamp(id, now: now) ?? .distantPast) <= record.at
        else { return false }
        onLog("focus: w\(id.raw) followed the last window's close, dropped")
        undoReport(of: id, effects)
        yieldEmptiedSpace()
        return true
    }

    /// How long the record can still decide, nil once over.
    func emptiedSpaceLiveFor() -> TimeInterval? {
        guard let record = desktopYield.emptied else { return nil }
        let left =
            Self.emptiedSpaceWindow
            - wallClock().timeIntervalSince(record.at)
        return left > 0 ? left : nil
    }

    /// The gate's wait for this file: the record, or a report whose
    /// removal may still come.
    func emptiedSpaceGateFor() -> TimeInterval? {
        let lead = desktopYield.followed.map {
            Self.emptiedSpaceLead - wallClock().timeIntervalSince($0.at)
        }
        let wait = max(emptiedSpaceLiveFor() ?? 0, lead ?? 0)
        return wait > 0 ? wait : nil
    }

    /// Whether a report's follow may still fire. It stands then even
    /// with no newer key, which a close-return in between retires.
    private func followPending(_ report: EmptiedSpace.Followed?) -> Bool {
        guard let report else { return false }
        return isHiddenWindow(report.window)
            && wallClock().timeIntervalSince(report.at)
                < Self.focusFollowDwell
    }

    /// Whether an honored report was macOS's pick ahead of the removal
    /// (a ⌘Q: the app is gone before its window is). Only the closing
    /// app's own window, or any once that app has exited: an app that
    /// merely closed a window as the user left it was left by the
    /// user. The closing press is older than the report, so a press
    /// that old proves nothing. No newer key stands where the app's
    /// first window went ahead and its close-return took the focus.
    private func ranAhead(
        _ report: EmptiedSpace.Followed?,
        ofClosing pid: pid_t?
    ) -> Bool {
        guard let report, let pid else { return false }
        let now = wallClock()
        return (newerKey == nil || newerKey == report.window)
            && now.timeIntervalSince(report.at) < Self.emptiedSpaceLead
            && isHiddenWindow(report.window)
            && (state.windows[report.window]?.pid == pid
                || !eventLoop.processIdentity.runs(pid))
            && !userPressed(since: report.at, now: now)
    }

    /// Undoes such a report: the follow and the trackers. The focus
    /// recency, the Desktop memory and the sent `focus_change` stand.
    private func takeBack(_ report: EmptiedSpace.Followed) {
        onLog(
            "focus: w\(report.window.raw) ran ahead of the last "
                + "window's close, taken back"
        )
        deferred.cancel(.focusFollow)
        raiseHandBack.newerKey = nil
        func living(_ id: WindowID?) -> WindowID? {
            id.flatMap { state.windows[$0] == nil ? nil : $0 }
        }
        state.workspaces.restore(
            FocusTrackers(
                space: report.before.space,
                focused: living(report.before.focused),
                lastFocused: living(report.before.lastFocused),
                candidate: living(report.before.candidate)
            )
        )
        yieldEmptiedSpace()
        updateBars()
    }

    private func yieldEmptiedSpace() {
        if desktopYield.emptied?.yielded == false {
            desktopYield.emptied?.yielded = true
            yieldToDesktop()
        }
        updateBorders()
        updateMarks()
    }

    private func isHiddenWindow(_ id: WindowID) -> Bool {
        state.windows[id] != nil && !isOnShownSpace(id)
    }

    /// Whether the user clicked or pressed a stamped key after
    /// `moment`, whatever app it brought forward. Unlike
    /// `pressedForward(after:)` it needs no activation: ⌘` brings no
    /// app forward, and the pick is spent before this record ends.
    private func userPressed(since moment: Date, now: Date) -> Bool {
        leftPress(since: moment)
            || pressedActivation.keyPressed(after: moment, now: now)
    }
}
