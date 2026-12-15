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
        let before: FocusTrackers
        let at: Date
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
    /// the focus follow's dwell, past which the Space has switched.
    /// Measured up to 0.06 s on a ⌘Q (2026-12-16).
    static let emptiedSpaceLead: TimeInterval = 0.25

    /// Arms the record for a removal whose return has nothing to
    /// raise; `pid` owned the window.
    func noteEmptiedSpace(closing pid: pid_t?) {
        guard let space = activeSpace, focusedWindowID == nil,
            state.maximizedWindow(of: space) == nil
        else { return }
        desktopYield.emptied = EmptiedSpace(
            at: wallClock(),
            keyWrites: state.workspaces.keyWrites,
            known: Set(state.windows.all.map(\.id))
        )
        holdKeyStampGate()
        takeBackEarlyReport(closing: pid)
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
        desktopYield.followed = effects.trackersBefore.flatMap {
            isHiddenWindow(id)
                ? .init(window: id, before: $0, at: wallClock()) : nil
        }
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

    /// How long the record can still decide, nil once over; holds the
    /// key stamp gate, or a ⌘Tab in it would go unseen.
    func emptiedSpaceLiveFor() -> TimeInterval? {
        guard let record = desktopYield.emptied else { return nil }
        let left =
            Self.emptiedSpaceWindow
            - wallClock().timeIntervalSince(record.at)
        return left > 0 ? left : nil
    }

    /// Undoes a report that came AHEAD of the removal (a ⌘Q: the app
    /// is gone before its window is). Only the closing app's own
    /// window, or any once that app has exited: an app that merely
    /// closed a window as the user left it was left by the user. The
    /// closing press is older than the report, so it never counts.
    private func takeBackEarlyReport(closing pid: pid_t?) {
        guard let report = desktopYield.followed else { return }
        desktopYield.followed = nil
        let now = wallClock()
        guard let pid,
            now.timeIntervalSince(report.at) < Self.emptiedSpaceLead,
            newerKey == report.window, isHiddenWindow(report.window),
            state.windows[report.window]?.pid == pid
                || !eventLoop.processIdentity.runs(pid),
            !userPressed(since: report.at, now: now),
            !recentClickReached(report.window, now: now)
        else { return }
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

    /// Whether no Space on any screen or area shows the window.
    private func isHiddenWindow(_ id: WindowID) -> Bool {
        guard let window = state.windows[id],
            let space = state.renderSpace(of: window)
        else { return false }
        return !state.workspaces.visibleSpaces.contains(space)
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
