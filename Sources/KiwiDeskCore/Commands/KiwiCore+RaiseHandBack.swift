import Foundation

/// What a raise sequence reads to tell the focus it hands back from
/// one the user took while it ran (#3847).
@MainActor
final class RaiseHandBack {
    /// A focus honored outside the anchor, in `space`'s time: the key
    /// is on `window` while the active Space waits for the follow.
    struct NewerKey {
        var window: WindowID
        let space: SpaceID?
    }

    /// An app KiwiDesk brought forward with no window raise, which
    /// `selfRaiseStamps` cannot name. A nil `pid` is the desktop's.
    struct Activation {
        let pid: pid_t?
        let anchor: WindowID?
        let at: Date
    }

    /// The anchor and the app in front as a sequence began.
    struct Baseline {
        let anchor: WindowID?
        let front: pid_t?
    }

    enum Verdict: Equatable {
        case reassert
        case yield(to: WindowID)
        case standDown
    }

    var newerKey: NewerKey?
    var activation: Activation?
    var baseline: Baseline?
}

/// A ⌘Tab during a running raise wins over the sequence's closing
/// re-assert, save onto a window or app KiwiDesk raised itself within
/// the echo window (#3847 ▸ Ruling).
extension KiwiCore {
    /// The window holding the key outside the active Space's anchor,
    /// nil once a Space switch or its close made the record stale.
    var newerKey: WindowID? {
        guard let key = raiseHandBack.newerKey,
            key.space == state.workspaces.activeSpace,
            key.window != focusedWindowID,
            state.windows[key.window] != nil
        else { return nil }
        return key.window
    }

    /// Records an honored report's window, or clears the record where
    /// the report put the key on the anchor.
    func noteNewerKey(_ id: WindowID) {
        raiseHandBack.newerKey =
            id == focusedWindowID
            ? nil
            : .init(window: id, space: state.workspaces.activeSpace)
    }

    /// Brings an app forward with no window to raise. The one door, so
    /// a late landing of it never reads as the user's ⌘Tab.
    func activateApp(_ pid: pid_t) {
        noteOwnActivation(pid)
        openOrFocus.activate(pid)
    }

    /// Hands the keyboard to the desktop, recorded like `activateApp`.
    func yieldToDesktop() {
        noteOwnActivation(nil)
        desktopFocusYield?()
    }

    private func noteOwnActivation(_ pid: pid_t?) {
        raiseHandBack.activation = .init(
            pid: pid,
            anchor: focusedWindowID,
            at: wallClock()
        )
    }

    /// Records the app in front as a sequence begins. One starting for
    /// the same anchor inside a running sequence keeps that one's: the
    /// app in front by now may be the user's.
    func noteRaiseBaseline() {
        let anchor = focusedWindowID
        if zOrderRestoresInFlight > 0,
            let running = raiseHandBack.baseline,
            running.anchor == anchor
        {
            return
        }
        raiseHandBack.baseline = .init(
            anchor: anchor,
            front: frontmostPIDProvider?()
        )
    }

    /// Whether a sequence's completion re-asserts `anchor`. False
    /// where the focus moved on during the raises: a window macOS
    /// reported takes the front back, and no float raise owed to
    /// `anchor` is left to take it again.
    func raiseHandsBack(to anchor: WindowID) -> Bool {
        let verdict = raiseVerdict(for: anchor)
        guard verdict != .reassert else { return true }
        floatRaiseDebt.owed = nil
        deferred.cancel(.floatRaise)
        guard case .yield(let key) = verdict else {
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
        if let key = newerKey, let keyPID = state.windows[key]?.pid,
            owns(front: front, pid: keyPID) || raiseLentFront(to: front)
        {
            return raiseCrossesDesktops(key) ? .standDown : .yield(to: key)
        }
        guard !owns(front: front, pid: pid),
            let before = raiseHandBack.baseline?.front,
            !owns(front: front, pid: before),
            !raiseLentFront(to: front),
            !broughtForward(front, before: anchor)
        else { return .reassert }
        return .standDown
    }

    /// Whether `front`'s app owns a window a z-order raise of ours
    /// lifted within the echo window.
    func raiseLentFront(to front: pid_t) -> Bool {
        let now = wallClock()
        return zOrderRaiseEchoes.contains { id, stamp in
            now.timeIntervalSince(stamp) < Self.zOrderRaiseEchoWindow
                && state.windows[id].map {
                    owns(front: front, pid: $0.pid)
                } ?? false
        }
    }

    /// Whether `front` is an app KiwiDesk focused itself a moment ago,
    /// its activation landing behind a later command. An app brought
    /// forward under `anchor` was asked for and keeps the front.
    private func broughtForward(_ front: pid_t, before anchor: WindowID)
        -> Bool
    {
        let now = wallClock()
        let raised = selfRaiseStamps.keys.contains { id in
            freshSelfRaise(id, now: now)
                && state.windows[id].map {
                    owns(front: front, pid: $0.pid)
                } ?? false
        }
        if raised { return true }
        guard let activation = raiseHandBack.activation,
            activation.anchor != anchor,
            now.timeIntervalSince(activation.at) < Self.selfRaiseEchoWindow
        else { return false }
        return activation.pid.map { owns(front: front, pid: $0) } ?? true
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
