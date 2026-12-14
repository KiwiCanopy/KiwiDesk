import Foundation

/// What a raise sequence reads to tell the focus it hands back from
/// one the user took while it ran (#3847).
@MainActor
final class RaiseHandBack {
    /// A focus honored outside the anchor: the key is on `window`
    /// while the active Space waits for the follow. Over once KiwiDesk
    /// sets the focus or the active Space itself.
    struct NewerKey: Equatable {
        var window: WindowID
        let keyWrites: Int
    }

    /// An app KiwiDesk brought forward with no window raise, which
    /// `selfRaiseStamps` cannot name.
    struct Activation {
        let pid: pid_t
        var anchor: WindowID?
        let at: Date
    }

    /// The anchor and the app in front as a sequence began.
    struct Baseline {
        var anchor: WindowID?
        let front: pid_t?
    }

    /// The app in front as the anchor took the focus, ahead of any
    /// sequence for it: an app switched to in between is in front by
    /// the time a sequence begins, and a slow one has not reported.
    struct AnchorFront {
        var anchor: WindowID
        let front: pid_t?
        let at: Date
        /// The apps KiwiDesk was still bringing forward for an earlier
        /// focus, whose landing can outlive their own raise stamps.
        let ours: Set<pid_t>
    }

    enum Verdict: Equatable {
        case reassert
        case yield(to: WindowID)
        case standDown
    }

    var newerKey: NewerKey?
    var activation: Activation?
    /// The activation a desktop hand-over replaced, which can still
    /// land behind it (#3861).
    var outrun: Activation?
    var baseline: Baseline?
    var anchorFront: AnchorFront?
    /// The apps whose windows a sequence raised, so lent the front, by
    /// the sequence's end. Kept here since a later sequence releases
    /// the z-order stamp of a window an earlier one raised.
    var lent: [pid_t: Date] = [:]

    /// Follows a native-tab re-key.
    func rekey(old: WindowID, new: WindowID) {
        if newerKey?.window == old { newerKey?.window = new }
        if activation?.anchor == old { activation?.anchor = new }
        if baseline?.anchor == old { baseline?.anchor = new }
        if outrun?.anchor == old { outrun?.anchor = new }
        if anchorFront?.anchor == old { anchorFront?.anchor = new }
    }
}

/// A ⌘Tab during a running raise wins over the sequence's closing
/// re-assert, save onto a window or app KiwiDesk raised itself within
/// the echo window (#3847 ▸ Ruling).
extension KiwiCore {
    /// The window holding the key outside the active Space's anchor,
    /// nil once a focus KiwiDesk set made the record stale.
    var newerKey: WindowID? {
        guard let key = raiseHandBack.newerKey,
            key.keyWrites == state.workspaces.keyWrites,
            key.window != focusedWindowID,
            state.windows[key.window] != nil
        else { return nil }
        return key.window
    }

    /// Records an honored report's window, or clears the record where
    /// the report put the key on the anchor. A window just sent away
    /// re-reports by itself and is no focus the user took (#482), and
    /// neither is the old window an app re-reports as a sibling of it
    /// is raised (#465), unless a click reached it.
    func noteNewerKey(_ id: WindowID) {
        if id == focusedWindowID {
            raiseHandBack.newerKey = nil
            // A command's own reading is the earlier one.
            if freshAnchorFront(of: id) == nil { noteAnchorFront(id) }
            return
        }
        let now = wallClock()
        guard !moveLatch.isLatched(id),
            !siblingRaiseOutranks(id, now: now)
                || recentClickReached(id, now: now)
        else { return }
        raiseHandBack.newerKey = .init(
            window: id,
            keyWrites: state.workspaces.keyWrites
        )
    }

    /// Ends the record of `id` as its follow finds the app left again,
    /// for an app KiwiDesk may not track and so writes nothing for. A
    /// running raise decides by its closing re-assert instead.
    func endLeftKey(_ id: WindowID) {
        guard raiseHandBack.newerKey?.window == id,
            zOrderRestoresInFlight == 0, keyLeft(id)
        else { return }
        raiseHandBack.newerKey = nil
    }

    /// Whether the user left `id`'s app: another is in front, and no
    /// recent raise lent it the front. The age is read here, since
    /// `lent` is pruned only as the next sequence starts.
    private func keyLeft(_ id: WindowID) -> Bool {
        guard let front = frontmostPIDProvider?(),
            let pid = state.windows[id]?.pid
        else { return false }
        let now = wallClock()
        return !owns(front: front, pid: pid)
            && !raiseHandBack.lent.contains {
                owns(front: front, pid: $0.key)
                    && now.timeIntervalSince($0.value)
                        < Self.zOrderRaiseEchoWindow
            }
    }

    /// Brings an app forward with no window to raise. The one door, so
    /// a late landing of it never reads as the user's ⌘Tab.
    func activateApp(_ pid: pid_t) {
        noteOwnActivation(pid)
        openOrFocus.activate(pid)
    }

    /// Reopens a running app, or launches one. A launch has no process
    /// to record yet.
    func reopenApp(_ bundleID: String) -> Bool {
        let running = openOrFocus.runningAppPID(bundleID)
        guard openOrFocus.openApp(bundleID, .reopen) else { return false }
        if let running { noteOwnActivation(running) }
        return true
    }

    func noteOwnActivation(_ pid: pid_t) {
        raiseHandBack.activation = .init(
            pid: pid,
            anchor: focusedWindowID,
            at: wallClock()
        )
    }

    /// Records a desktop hand-over, keeping the activation it outran.
    func noteDesktopActivation(_ pid: pid_t) {
        if let last = raiseHandBack.activation, last.pid != pid {
            raiseHandBack.outrun = last
        }
        noteOwnActivation(pid)
    }

    /// Ends the record of a hand-over that brought nothing forward,
    /// never a newer activation's.
    func forgetDesktopActivation(_ pid: pid_t) {
        guard raiseHandBack.activation?.pid == pid else { return }
        raiseHandBack.activation = raiseHandBack.outrun
        raiseHandBack.outrun = nil
    }

    /// Records the app in front as a sequence begins. One starting for
    /// the same anchor inside a running sequence keeps that one's: the
    /// app in front by now may be the user's.
    func noteRaiseBaseline() {
        let anchor = focusedWindowID
        if zOrderRestoresInFlight > 0 {
            if raiseHandBack.baseline?.anchor == anchor { return }
        } else {
            let now = wallClock()
            raiseHandBack.lent = raiseHandBack.lent.filter {
                now.timeIntervalSince($0.value) < Self.zOrderRaiseEchoWindow
            }
        }
        raiseHandBack.baseline = .init(
            anchor: anchor,
            front: frontmostPIDProvider?()
        )
    }

    /// Records what a sequence raised, ahead of its completion.
    func noteRaiseLent(_ raised: [WindowID]) {
        let now = wallClock()
        for pid in raised.compactMap({ state.windows[$0]?.pid }) {
            raiseHandBack.lent[pid] = now
        }
    }

    /// Whether a sequence's completion re-asserts `anchor`. False
    /// where the focus moved on during the raises: a window macOS
    /// reported takes the front back, and no float raise owed to
    /// `anchor` is left to take it again.
    func raiseHandsBack(to anchor: WindowID) -> Bool {
        let verdict = raiseVerdict(for: anchor)
        guard verdict != .reassert else { return true }
        if floatRaiseDebt.owed == anchor { floatRaiseDebt.owed = nil }
        if focusedWindowID == anchor { deferred.cancel(.floatRaise) }
        guard case .yield(let key) = verdict else {
            if let newerKey, keyLeft(newerKey) { raiseHandBack.newerKey = nil }
            onLog("raise: w\(anchor.raw) stands down, another app in front")
            return false
        }
        onLog("raise: w\(anchor.raw) yields to w\(key.raw)")
        raiseWindow(key)
        if state.windows[key]?.isSticky != true {
            scheduleFocusFollow(key)
        }
        return false
    }

    func raiseVerdict(for anchor: WindowID) -> RaiseHandBack.Verdict {
        guard let front = frontmostPIDProvider?(),
            let pid = state.windows[anchor]?.pid
        else { return .reassert }
        // Its own app, or one a raise of ours lent the front.
        if let key = focusTaken(since: anchor),
            let keyPID = state.windows[key]?.pid,
            owns(front: front, pid: keyPID) || raiseLentFront(to: front)
        {
            return raiseCrossesDesktops(key) ? .standDown : .yield(to: key)
        }
        guard !owns(front: front, pid: pid),
            cameForward(front, over: anchor),
            !raiseLentFront(to: front),
            !broughtForward(front, before: anchor)
        else { return .reassert }
        return .standDown
    }

    /// The window macOS reported since the sequence began: a newer
    /// key, or a sticky visitor, which is the anchor itself by now.
    private func focusTaken(since anchor: WindowID) -> WindowID? {
        if let newerKey { return newerKey }
        return focusedWindowID == anchor ? nil : focusedWindowID
    }

    private func raiseLentFront(to front: pid_t) -> Bool {
        raiseHandBack.lent.keys.contains { owns(front: front, pid: $0) }
    }

    /// Whether `front` is an app KiwiDesk focused itself a moment ago,
    /// its activation landing behind a later command. An app brought
    /// forward under `anchor` was asked for and keeps the front.
    private func broughtForward(_ front: pid_t, before anchor: WindowID)
        -> Bool
    {
        let now = wallClock()
        if let activation = freshActivation(now: now),
            owns(front: front, pid: activation.pid)
        {
            return activation.anchor != anchor
        }
        return selfRaiseStamps.keys.contains { id in
            freshSelfRaise(id, now: now)
                && state.windows[id].map {
                    owns(front: front, pid: $0.pid)
                } ?? false
        }
    }

    /// Whether a raise of KiwiDesk's from before `moment` brought
    /// `front` forward: for the focus, for the stacking order, with no
    /// window, or lent by a sequence that ended since. Such an app can
    /// land late; a raise behind `moment` is a newer move.
    func raisedAhead(_ front: pid_t, of moment: Date, now: Date) -> Bool {
        func recent(_ at: Date) -> Bool {
            at <= moment
                && now.timeIntervalSince(at) < Self.zOrderRaiseEchoWindow
        }
        let lent = raiseHandBack.lent.contains {
            recent($0.value) && owns(front: front, pid: $0.key)
        }
        let activated = [raiseHandBack.activation, raiseHandBack.outrun]
            .contains {
                $0.map { recent($0.at) && owns(front: front, pid: $0.pid) }
                    ?? false
            }
        let focused = selfRaiseStamps.filter {
            $0.value <= moment && freshSelfRaise($0.key, now: now)
        }
        let stacked = zOrderRaiseEchoes.filter { recent($0.value) }
        return lent || activated
            || (Array(focused.keys) + Array(stacked.keys)).contains {
                state.windows[$0].map { owns(front: front, pid: $0.pid) }
                    ?? false
            }
    }

    /// Undoes a dropped report. A window of another Space leaves that
    /// Space its own focus.
    func undoReport(of id: WindowID, _ effects: AppliedEffects) {
        if let before = effects.trackersBefore {
            state.workspaces.restore(before)
        } else {
            revertFocusEcho(of: id, effects)
        }
    }

    /// Puts the trackers back where a dropped echo of a window in the
    /// active Space found them. `keyBefore` may sit on another shown
    /// Space's window, which keeps the key (#3847).
    func revertFocusEcho(of id: WindowID, _ effects: AppliedEffects) {
        guard let intended = effects.focusBefore,
            let space = state.workspaces.space(of: intended)
        else { return }
        let key = effects.keyBefore.flatMap {
            $0 == id || state.windows[$0] == nil ? nil : $0
        }
        state.workspaces.restore(
            FocusTrackers(
                space: space,
                focused: intended,
                lastFocused: key ?? intended,
                candidate: effects.candidateBefore
            )
        )
    }
}
